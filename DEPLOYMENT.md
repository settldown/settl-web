# Production deploys (EC2 + Docker)

Flow: push to `main` → GitHub Actions runs checks → builds the image with the
prod env file → pushes `settl:<sha>` to ECR → tells the EC2 host (via AWS SSM,
no SSH) to run `/opt/settl/deploy.sh <sha>` → new container starts in the idle
slot, is health-checked, nginx is flipped to it and reloaded.

Replace `<ACCOUNT_ID>`, `<REGION>`, `<INSTANCE_ID>`, `<ORG>/<REPO>` below.

## 1. AWS (one time)

**ECR repository**

```bash
aws ecr create-repository --repository-name settl --region <REGION>
# keep the last 20 images
aws ecr put-lifecycle-policy --repository-name settl --region <REGION> \
  --lifecycle-policy-text '{"rules":[{"rulePriority":1,"selection":{"tagStatus":"any","countType":"imageCountMoreThan","countNumber":20},"action":{"type":"expire"}}]}'
```

**EC2 instance role** (attach to the instance): managed policies
`AmazonSSMManagedInstanceCore` and `AmazonEC2ContainerRegistryReadOnly`.
Check the instance shows up as Online in Systems Manager → Fleet Manager
(the SSM agent is preinstalled on Amazon Linux and Ubuntu AMIs; it only needs
outbound HTTPS).

**GitHub OIDC provider**: IAM → Identity providers → add OpenID Connect,
URL `https://token.actions.githubusercontent.com`, audience `sts.amazonaws.com`.

**Deploy role** (e.g. `settl-github-deploy`), trust policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::<ACCOUNT_ID>:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
          "token.actions.githubusercontent.com:sub": "repo:<ORG>/<REPO>:environment:production"
        }
      }
    }
  ]
}
```

Permissions policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "ecr:GetAuthorizationToken",
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "ecr:BatchCheckLayerAvailability",
        "ecr:InitiateLayerUpload",
        "ecr:UploadLayerPart",
        "ecr:CompleteLayerUpload",
        "ecr:PutImage",
        "ecr:BatchGetImage",
        "ecr:GetDownloadUrlForLayer",
        "ecr:DescribeImages"
      ],
      "Resource": "arn:aws:ecr:<REGION>:<ACCOUNT_ID>:repository/settl"
    },
    {
      "Effect": "Allow",
      "Action": "ssm:SendCommand",
      "Resource": [
        "arn:aws:ec2:<REGION>:<ACCOUNT_ID>:instance/<INSTANCE_ID>",
        "arn:aws:ssm:<REGION>::document/AWS-RunShellScript"
      ]
    },
    {
      "Effect": "Allow",
      "Action": ["ssm:GetCommandInvocation", "ssm:ListCommandInvocations"],
      "Resource": "*"
    }
  ]
}
```

## 2. GitHub (one time)

Settings → Environments → create `production`, set deployment branches to
`main` only (optionally add yourself as a required reviewer).

In that environment add:

- Variables: `AWS_REGION`, `AWS_DEPLOY_ROLE_ARN`, `EC2_INSTANCE_ID`
- Secret: `PROD_ENV_FILE`, the env file used for the production build:

  ```
  PUBLIC_FORM_ENDPOINT=https://script.google.com/macros/s/.../exec
  DISTRIBUTION_DOMAIN_NAME=abc123.cloudfront.net
  VERCEL_ENV=production
  ```

  `VERCEL_ENV=production` is required: without it every page gets
  `noindex` and the form's `returnTo` points at localhost. The Docker build
  fails on purpose if it's missing.

## 3. EC2 host (one time)

```bash
# Docker (Amazon Linux 2023: sudo dnf install -y docker; Ubuntu: see docs.docker.com)
sudo systemctl enable --now docker
aws --version   # preinstalled on AL2023; Ubuntu: sudo snap install aws-cli --classic

sudo mkdir -p /opt/settl /etc/settl
sudo install -m 750 scripts/deploy.sh /opt/settl/deploy.sh
sudo install -m 644 deploy/deploy.env.example /etc/settl/deploy.env
sudo nano /etc/settl/deploy.env    # fill in IMAGE_REPO / AWS_REGION
```

If you change `scripts/deploy.sh` in the repo later, re-copy it to the host.

## 4. Cutover (zero downtime)

1. Merge the workflow to `main` (or run it manually). The first deploy starts
   `settl-8081` and writes `/etc/nginx/settl-upstream.conf`. Your live site is
   still served from the old dist folder because the site config doesn't use
   that file yet.
2. Check it: `curl -I http://127.0.0.1:8081/`
3. Edit your site config to match `deploy/nginx/settlhere.com.conf`, then
   `sudo nginx -t && sudo systemctl reload nginx`.
4. If certbot renews with `--webroot`, keep a
   `location /.well-known/acme-challenge/` block pointing at that webroot.
   With the `--nginx` plugin nothing changes.

Keep the old dist folder around for a while as a manual fallback.

Note: the photos are fetched from CloudFront during the build, so if
`DISTRIBUTION_DOMAIN_NAME` is wrong the build still succeeds but the team
section shows placeholders. Check the About page after the first deploy.

## Rollback

- GitHub: Actions → Deploy production → Run workflow → `rollback_tag` = SHA.
- On the host: `sudo /opt/settl/deploy.sh "$(cat /var/lib/settl/previous_tag)"`

## Testing failure modes

- Bad tag: `sudo /opt/settl/deploy.sh deadbeef` → fails at pull, site untouched.
- Broken nginx config:
  `echo 'bogus;' | sudo tee /etc/nginx/conf.d/zz-test.conf`, run a deploy,
  watch it abort with the upstream reverted, then
  `sudo rm /etc/nginx/conf.d/zz-test.conf`.
- Local image test (put the three prod values in a local `.env.production`):
  `docker build --secret id=env,src=.env.production -t settl:local . && docker run --rm -p 8080:8080 settl:local`
  then open http://localhost:8080/about and http://localhost:8080/about.html
  (the second should redirect to the first).

## Security notes

- SSH (22) is no longer needed for deploys; close it or limit it to your IP.
  Use Session Manager for a shell.
- The deploy role can run root commands on the instance via SSM. That's the
  same trust level an SSH deploy key would have; it's gated by the
  `production` environment's branch rule.
- Anything in `PROD_ENV_FILE` that the site uses ends up in the built HTML/JS.
  Don't put real secrets (private API keys, AWS secret keys) in it.

# Salesforce CI/CD Setup (GitHub Actions)

This project now includes:

- `.github/workflows/validate-pr.yml`: validates metadata for pull requests to `chakki`
- `.github/workflows/deploy-main.yml`: deploys metadata automatically on merge to `chakki`

## One-time setup in GitHub

1. Open your repository in GitHub.
2. Go to **Settings > Secrets and variables > Actions**.
3. Create a new repository secret:
   - Name: `SFDX_AUTH_URL`
   - Value: an auth URL from your target Salesforce org.

## Generate `SFDX_AUTH_URL`

Run these commands locally after logging in to the target org:

```bash
sf org login web --alias ci-org
sf org display --target-org ci-org --verbose
```

Copy the `Sfdx Auth Url` value and store it in the `SFDX_AUTH_URL` GitHub secret.

## How it works

- Pull request to `chakki`: workflow runs `sf project deploy validate` with `RunLocalTests`
- Merge to `chakki`: workflow runs `sf project deploy start` with `RunLocalTests`

## Notes

- Ensure the connected org user has deployment permissions.
- If your org has a lot of Apex tests, runtime may increase.
- You can manually trigger deploy from **Actions** tab using `workflow_dispatch`.

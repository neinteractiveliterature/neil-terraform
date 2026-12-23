# Apps here read their SSM parameters when they're deployed. This redeploys them when one changes.
#
# The GitHub App (neil-redeploy-on-ssm-change) was created by hand, and its private key stored in SSM by hand, which
# keeps it out of the state. Which repositories it can reach is set on its installation in GitHub.
module "redeploy_on_ssm_change" {
  source = "git::https://github.com/neinteractiveliterature/neil-terraform-modules.git//redeploy_on_ssm_change?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"

  targets = {
    "/larp-library/production/" = { repository = "neinteractiveliterature/larp_library" }
    "/rotator/production/"      = { repository = "neinteractiveliterature/rotator" }
  }
  github_app_id              = "Iv23liGuguAcsMNZcG1O"
  private_key_parameter_name = "/github-apps/redeploy/private-key"
  alarm_actions              = [module.intercode_aws_resources.alarm_sns_topic_arn]
}

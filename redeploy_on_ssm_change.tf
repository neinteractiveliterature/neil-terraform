# Apps here read their SSM parameters when they're deployed or when their tasks start. This redeploys them when one
# changes.
#
# The GitHub App (neil-redeploy-on-ssm-change) was created by hand, and its private key stored in SSM by hand, which
# keeps it out of the state. Which repositories it can reach is set on its installation in GitHub.
module "redeploy_on_ssm_change" {
  source = "git::https://github.com/neinteractiveliterature/neil-terraform-modules.git//redeploy_on_ssm_change?ref=${local.neil_modules_ref}"

  targets = {
    "/larp-library/production/" = {
      github_workflow = {
        repository     = "neinteractiveliterature/larp_library"
        workflow       = "release.yml"
        latest_release = true
      }
    }
    # It deploys every push to main rather than releases
    "/neil-website/production/" = {
      github_workflow = {
        repository = "neinteractiveliterature/www.interactiveliterature.org"
        workflow   = "deploy.yml"
        ref        = "main"
      }
    }
    "/rotator/production/" = {
      github_workflow = {
        repository     = "neinteractiveliterature/rotator"
        workflow       = "release.yml"
        latest_release = true
      }
    }
    # Its tasks restart on their current task definition, so this doesn't change which release is running
    (module.intercode_production.ssm_parameter_prefix) = { ecs = module.intercode_production.ecs_services }
  }
  github_app_id              = "Iv23liGuguAcsMNZcG1O"
  private_key_parameter_name = "/github-apps/redeploy/private-key"
  alarm_actions              = [module.intercode_production.alarm_sns_topic_arn]
}

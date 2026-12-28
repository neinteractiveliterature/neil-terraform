# Protection for this repository's main branch. Applies run from a local checkout, so main is the record of what should be
# live. Admins can edit or remove rulesets, so these guard against mistakes and limited tokens, not against admins.

resource "github_repository" "neil_terraform" {
  name             = "neil-terraform"
  description      = "Infrastructure-as-code setup for NEIL"
  allow_auto_merge = true
  has_issues       = true
  has_projects     = true
  has_wiki         = true
}

# No bypass: nobody has a routine reason to rewrite or delete main
resource "github_repository_ruleset" "main_history" {
  repository  = github_repository.neil_terraform.name
  name        = "main: keep history"
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  rules {
    deletion         = true
    non_fast_forward = true
  }
}

# Separate from the above so that admins can still push straight to main
resource "github_repository_ruleset" "main_review" {
  repository  = github_repository.neil_terraform.name
  name        = "main: pull request and checks"
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  bypass_actors {
    actor_type  = "RepositoryRole"
    actor_id    = 5 # admin
    bypass_mode = "always"
  }

  rules {
    pull_request {
      required_approving_review_count = 0
    }

    required_status_checks {
      # Don't add "plan": it doesn't run on every pull request, and a required check that never reports blocks the merge
      required_check {
        context        = "opentofu-validate"
        integration_id = 15368 # GitHub Actions
      }
    }
  }
}

# Workflows that need to write ask for it in their own permissions block
resource "github_workflow_repository_permissions" "neil_terraform" {
  repository                       = github_repository.neil_terraform.name
  default_workflow_permissions     = "read"
  can_approve_pull_request_reviews = false
}

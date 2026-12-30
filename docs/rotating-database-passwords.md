# Rotating a database password with no downtime

Apps on the `neil-production` server connect with a password that Terraform manages, through
`modules/postgres_database`. A Postgres role has only one password, so changing it in place makes every new connection
fail until the app has the new one. Each of these databases therefore has two interchangeable login roles:

- `<role>` ("a"), which owns the database.
- `<role>_b` ("b"), which owns nothing. It is a member of a and assumes it at login, so whatever it creates is owned
  by a.

The module's `password_version` picks the one the app is given: a for odd numbers, b for even ones. Raising it by one
gives the other role a new password and moves the app to it, while the password it was using keeps working.

Set it in the app's `postgres_database` module call. Listmonk's, Larp Library's, Rotator's and the website's calls are inside their own modules.
Intercode signs in with IAM auth, so it has nothing to rotate.

## Rotating

1. **Check the last rotation finished.** The app must no longer be using the role that's about to get a new password.
   As `neiladmin`:

   ```sql
   select usename, count(*) from pg_stat_activity where datname = '<database>' group by usename;
   ```

   `usename` is the login role. You should see only the live one (with `password_version = 1`, that's `<role>`).

2. **Raise `password_version` by one** and `tofu apply`. Never raise it by more: skipping a number replaces the
   password the app is using.

3. **Get the new value to the app.**

   | App | What to do after applying |
   | --- | --- |
   | Listmonk | Nothing: the apply restarts it |
   | Rotator, Larp Library | Nothing: changing the SSM parameter runs the app's release workflow. Check that it succeeds |
   | NEIL website | Nothing: changing the SSM parameter runs the site's deploy workflow. Check that it succeeds |
   | Cantrip | Give it the URL from `tofu output` |

The old password stays valid until the next rotation. If it has leaked, rotate twice, finishing step 3 and checking
step 1 in between.

## If something goes wrong

The previous password still works, so anything that hasn't picked up the new one is unaffected. To go back, lower
`password_version` by one, apply, and get the value to the app straight away (step 3): this also replaces the password
that had just been generated, so anything already using it can't open new connections until it has the old one again.

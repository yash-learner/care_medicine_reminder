# Temporary backup of `care_reminders`

This directory is a copy of the CARE plugin scaffold generated on 2026-08-14
(commit `63d54b4` in the local clone). It exists only because the Cloud Agent
that generated it could not push to https://github.com/yash-learner/care_reminders
(GitHub App token scoped to `care`, `care_fe`, and `care_medicine_reminder`).

**Do not treat this as the canonical plugin repo.** A new Cloud Agent whose
environment includes `yash-learner/care_reminders` should:

```bash
git clone https://github.com/yash-learner/care_reminders.git
cd care_reminders
# copy files from this backup, then:
git add .
git commit -m "Scaffold care_reminders from the CARE plugin cookiecutter"
git push -u origin main
```

Then delete this `vendor/` tree from `care_medicine_reminder`.

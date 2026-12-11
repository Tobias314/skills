---
name: gh-comments
description: Work through the open review comments on the GitHub pull request of the current branch - fix what is valid and resolve it, reply to what is wrong or unclear and leave it open. Use when the user asks to address, handle, or resolve PR comments or review feedback. Takes a scope - `mine` (only the user's own comments) or `all`.
argument-hint: mine|all
---

# Address PR comments

Scripts live in this skill's `scripts/` folder. Both need `gh` (logged in) and `jq`.

## 1. Set the scope

The scope is `mine` (only comments written by the logged-in `gh` user) or `all`. Take it from the user's request. If they did not give one, ask, because the scope decides whose comments get answered in public.

## 2. Check the branch

- `git status` shows no uncommitted changes. If it does, stop and ask: you will commit your fixes, and they must not mix with the user's work.
- The branch is in sync with its remote (`git pull --ff-only` if it is behind).

## 3. Fetch the comments

```
scripts/fetch-comments.sh <scope>
```

It finds the PR of the current branch and prints JSON with three lists:

- `review_threads`: open inline threads. Can be replied to and **resolved**.
- `conversation_comments`: general PR comments. Cannot be resolved.
- `review_bodies`: the summary text of a review. Cannot be resolved.

Items this skill already handled in an earlier run are left out (see the marker and reactions in step 7). An empty result means nothing is left: tell the user and stop.

## 4. Triage every item

For each item, read the code it points at in its current state (`path` and `line`; `isOutdated: true` means the code has changed since the comment, so check whether it is already addressed). Read the whole thread: later replies can change or withdraw the request. Then put it in exactly one bucket:

- **fix**: the request is correct and clear. Change the code.
- **answer**: a question about the code, with no change needed. Reply with the answer and leave it open, so the reviewer decides whether the answer is enough.
- **push back**: the request is wrong: it misreads the code, breaks something else, or conflicts with the PR's goal or another comment. Reply with the reason, with evidence (code, docs, a test), and leave it open.
- **unclear**: you cannot tell what is wanted, or there are several reasonable readings, or it needs a decision only a human can make (product, design, scope). Reply with a concrete question that names the readings, and leave it open.

Judge each comment on its merit, including comments from bots and from the user. A comment is not valid just because a reviewer wrote it.

Triage is done when every item has a bucket and a one-line reason.

## 5. Confirm the plan

Show the user a table: link, author, bucket, reason, planned change or reply. Wait for their OK before you change code or post anything: replies are public and notify people. Skip this wait only if the user told you to proceed without asking.

## 6. Make the fixes

Work through the **fix** items one at a time. Keep each change limited to what the comment asks. Run the project's checks that cover the change (tests, linter, type checker). If a fix turns out wrong or impossible, move the item to **push back** or **unclear** and say why.

Commit each fix (or a group of fixes for the same concern) with a message that names the comment. Push once, when all fixes are committed. Fixes are done when every **fix** item has a pushed commit and the checks pass.

## 7. Respond

Reply bodies go on stdin. The script adds a note that Claude wrote the reply and a hidden marker so the next run skips it.

Review threads:

```
echo "Fixed in <sha>: <what changed>" | scripts/respond.sh reply <thread-id>
scripts/respond.sh resolve <thread-id>          # only for fix items
```

Conversation comments and review bodies cannot be resolved. Instead:

- Post **one** PR comment covering all of them: for each, link the comment and give the commit, answer, reason, or question. `scripts/respond.sh comment < body.md`
- Mark each one with a reaction, which also makes the next run skip it: `scripts/respond.sh react <id> done` (👍) for fix items, `scripts/respond.sh react <id> human` (👀) for all other buckets.

Responding is done when every triaged item has a reply (or a place in the summary comment) and every **fix** thread is resolved.

## 8. Report

Give the user the table from step 5 with the outcome of each item: commit, link to the reply, and whether it is resolved. List the items left open for them to look at first.

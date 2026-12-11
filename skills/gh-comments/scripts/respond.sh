#!/usr/bin/env bash
# Write back to a pull request. Reply bodies are read from stdin and get a note
# that Claude wrote them, plus the gh-comments marker, so fetch-comments.sh skips
# them on the next run.
#
# Usage:
#   respond.sh reply THREAD_ID          < body   reply inside a review thread
#   respond.sh resolve THREAD_ID                 mark a review thread resolved
#   respond.sh comment [PR]             < body   post a PR conversation comment
#   respond.sh react SUBJECT_ID done|human       react 👍 (done) or 👀 (needs a human)
#                                                to a conversation comment or review
set -euo pipefail

MARKER='<!-- gh-comments -->'
CLAUDE_NOTE='_This comment was written by Claude._'
cmd="${1:-}"

body_from_stdin() {
  local body
  body=$(cat)
  if [[ -z "${body//[[:space:]]/}" ]]; then
    echo "error: empty body on stdin" >&2
    exit 2
  fi
  printf '%s\n\n%s\n\n%s' "$body" "$CLAUDE_NOTE" "$MARKER"
}

case "$cmd" in
  reply)
    body=$(body_from_stdin)
    gh api graphql -f id="$2" -f body="$body" -f query='
      mutation($id: ID!, $body: String!) {
        addPullRequestReviewThreadReply(input: {pullRequestReviewThreadId: $id, body: $body}) {
          comment { url } } }' --jq '.data.addPullRequestReviewThreadReply.comment.url'
    ;;
  resolve)
    gh api graphql -f id="$2" -f query='
      mutation($id: ID!) { resolveReviewThread(input: {threadId: $id}) { thread { isResolved } } }' \
      --jq '.data.resolveReviewThread.thread.isResolved'
    ;;
  comment)
    body_from_stdin | gh pr comment ${2:+"$2"} --body-file -
    ;;
  react)
    case "${3:-}" in
      done) content=THUMBS_UP ;;
      human) content=EYES ;;
      *) echo "usage: $0 react SUBJECT_ID done|human" >&2; exit 2 ;;
    esac
    gh api graphql -f id="$2" -f content="$content" -f query='
      mutation($id: ID!, $content: ReactionContent!) {
        addReaction(input: {subjectId: $id, content: $content}) { reaction { content } } }' \
      --jq '.data.addReaction.reaction.content'
    ;;
  *)
    sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//' >&2
    exit 2
    ;;
esac

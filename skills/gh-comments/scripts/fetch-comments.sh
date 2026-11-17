#!/usr/bin/env bash
# Print the open comments of a pull request as JSON.
#
# Usage: fetch-comments.sh mine|all [PR]
#   mine  only comments written by the logged-in gh user
#   all   comments by everyone
#   PR    PR number or URL; defaults to the PR of the current branch
#
# Skips: resolved threads, threads whose last comment carries the gh-comments
# marker (already answered by this skill), and conversation comments / review
# bodies the logged-in user already reacted to with 👍 (done) or 👀 (needs a human).
set -euo pipefail

MARKER='<!-- gh-comments -->'
scope="${1:-}"
if [[ "$scope" != mine && "$scope" != all ]]; then
  echo "usage: $0 mine|all [PR]" >&2
  exit 2
fi

pr_json=$(gh pr view ${2:+"$2"} --json number,url,title,headRefName)
url=$(jq -r .url <<<"$pr_json")
number=$(jq -r .number <<<"$pr_json")
owner=$(cut -d/ -f4 <<<"$url")
repo=$(cut -d/ -f5 <<<"$url")
viewer=$(gh api user --jq .login)

gql() {
  gh api graphql --paginate -F owner="$owner" -F repo="$repo" -F number="$number" -f query="$1" --jq "$2" | jq -s .
}

threads=$(gql '
query($owner: String!, $repo: String!, $number: Int!, $endCursor: String) {
  repository(owner: $owner, name: $repo) { pullRequest(number: $number) {
    reviewThreads(first: 50, after: $endCursor) {
      pageInfo { hasNextPage endCursor }
      nodes { id isResolved isOutdated path line originalLine
        comments(first: 100) { nodes { author { login } body url diffHunk } } } } } } }' \
  '.data.repository.pullRequest.reviewThreads.nodes[]')

comments=$(gql '
query($owner: String!, $repo: String!, $number: Int!, $endCursor: String) {
  repository(owner: $owner, name: $repo) { pullRequest(number: $number) {
    comments(first: 100, after: $endCursor) {
      pageInfo { hasNextPage endCursor }
      nodes { id author { login } body url reactionGroups { content viewerHasReacted } } } } } }' \
  '.data.repository.pullRequest.comments.nodes[]')

reviews=$(gql '
query($owner: String!, $repo: String!, $number: Int!, $endCursor: String) {
  repository(owner: $owner, name: $repo) { pullRequest(number: $number) {
    reviews(first: 100, after: $endCursor) {
      pageInfo { hasNextPage endCursor }
      nodes { id author { login } body url state reactionGroups { content viewerHasReacted } } } } } }' \
  '.data.repository.pullRequest.reviews.nodes[]')

jq -n \
  --arg scope "$scope" --arg viewer "$viewer" --arg marker "$MARKER" \
  --argjson pr "$pr_json" --argjson threads "$threads" \
  --argjson comments "$comments" --argjson reviews "$reviews" '
  def login: (.author.login // "ghost");
  def wanted: $scope == "all" or login == $viewer;
  def handled: any(.reactionGroups[]; .viewerHasReacted and (.content == "THUMBS_UP" or .content == "EYES"));
  def top_level: map(select((.body | length) > 0 and (.body | contains($marker) | not) and wanted and (handled | not))
                     | {id, author: login, url, body} + (if .state then {state} else {} end));
  {
    pr: $pr,
    viewer: $viewer,
    scope: $scope,
    review_threads: [
      $threads[]
      | select(.isResolved | not)
      | .comments.nodes as $c
      | select(($c | length) > 0)
      | select($c[-1].body | contains($marker) | not)
      | select($c[0] | wanted)
      | {id, path, line, originalLine, isOutdated, url: $c[0].url,
         diffHunk: ($c[0].diffHunk // "" | split("\n") | .[-12:] | join("\n")),
         comments: [$c[] | {author: login, body}]}
    ],
    conversation_comments: ($comments | top_level),
    review_bodies: ($reviews | top_level)
  }'

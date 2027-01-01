{{/* vim: set filetype=mustache: */}}
{{/*
Expand the name of the chart.
*/}}
{{- define "erpnext.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "erpnext.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- $name := default .Chart.Name .Values.nameOverride -}}
{{- if contains $name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "erpnext.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Common labels
*/}}
{{- define "erpnext.labels" -}}
helm.sh/chart: {{ include "erpnext.chart" . }}
{{ include "erpnext.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{/*
Selector labels
*/}}
{{- define "erpnext.selectorLabels" -}}
app.kubernetes.io/name: {{ include "erpnext.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{/*
Create the name of the service account to use
*/}}
{{- define "erpnext.serviceAccountName" -}}
{{- if .Values.serviceAccount.create -}}
    {{ default (include "erpnext.fullname" .) .Values.serviceAccount.name }}
{{- else -}}
    {{ default "default" .Values.serviceAccount.name }}
{{- end -}}
{{- end -}}

{{/*
Create redis host name
*/}}
{{- define "redis.fullname" -}}
{{- printf "%s-%s" .Release.Name "redis" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Gets the mariadb host name
*/}}
{{- define "erpnext.mariadbHost" -}}
{{ .Values.mariadbHost }}
{{- end -}}

{{/*
Gets the redis socketio host name
*/}}
{{- define "erpnext.redisSocketIOHost" -}}
{{ .Values.redisSocketIOHost }}
{{- end -}}

{{/*
Gets the redis queue host name
*/}}
{{- define "erpnext.redisQueueHost" -}}
{{ .Values.redisQueueHost }}
{{- end -}}

{{/*
Gets the redis cache host name
*/}}
{{- define "erpnext.redisCacheHost" -}}
{{ .Values.redisCacheHost }}
{{- end -}}

{{/*
Bash snippet that prints the sites selected by jobs.migrate (mode/siteName/sites/sitesRegex), one per line.
Fails the render when the mode is unknown or the value it needs is empty.
*/}}
{{- define "erpnext.migrate.siteList" -}}
{{- if eq .Values.jobs.migrate.mode "single" -}}
echo {{ required "jobs.migrate.siteName is required when jobs.migrate.mode is \"single\"" .Values.jobs.migrate.siteName | quote }}
{{- else if eq .Values.jobs.migrate.mode "list" -}}
{{- if not .Values.jobs.migrate.sites }}{{ fail "jobs.migrate.sites must not be empty when jobs.migrate.mode is \"list\"" }}{{ end -}}
printf '%s\n'{{ range uniq .Values.jobs.migrate.sites }} {{ . | quote }}{{ end }}
{{- else if not (has .Values.jobs.migrate.mode (list "all" "regex")) -}}
{{- fail (printf "jobs.migrate.mode must be one of single, all, regex, list (got %q)" .Values.jobs.migrate.mode) -}}
{{- else -}}
{{- if eq .Values.jobs.migrate.mode "regex" -}}
sites_regex={{ required "jobs.migrate.sitesRegex is required when jobs.migrate.mode is \"regex\"" .Values.jobs.migrate.sitesRegex | quote }}
{{ end -}}
for site_dir in sites/*; do
  if [ -d "$site_dir" ] && [ -f "$site_dir/site_config.json" ]; then
    site=$(basename "$site_dir")
    {{- if eq .Values.jobs.migrate.mode "regex" }}
    if [[ $site =~ $sites_regex ]]; then echo "$site"; fi
    {{- else }}
    echo "$site"
    {{- end }}
  fi
done
{{- end -}}
{{- end -}}

{{/*
jobs.backup.olderThan as a whole number of minutes in base 10, e.g. "60". Fails the render when it is
not a whole number, 0 or more.
Numbers from a values file arrive as float64 (1000000 prints as 1e+06) and numbers from --set as int64,
so a number is checked as a number, not as text. A string of digits is read in base 10 ("010" is 10);
int would read it with base detection ("010" as octal 8, "08" as 0).
*/}}
{{- define "erpnext.backup.olderThan" -}}
{{- $v := .Values.jobs.backup.olderThan | default 0 -}}
{{- $minutes := "" -}}
{{- if kindIs "string" $v -}}
{{- if regexMatch "^[0-9]+$" $v -}}
{{- $digits := regexReplaceAll "^0+([0-9])" $v "${1}" -}}
{{- /* atoi returns 0 for a number too large for int: the comparison catches that. */ -}}
{{- if eq (toString (atoi $digits)) $digits }}{{ $minutes = $digits }}{{ end -}}
{{- end -}}
{{- else if or (kindIs "int" $v) (kindIs "int64" $v) (kindIs "float64" $v) -}}
{{- /* The last check fails when the number is too large for int and int would change it. */ -}}
{{- if and (ge (float64 $v) 0.0) (eq (float64 $v) (floor $v)) (eq (float64 (int $v)) (float64 $v)) -}}
{{- $minutes = toString (int $v) -}}
{{- end -}}
{{- end -}}
{{- if not $minutes -}}
{{- fail (printf "jobs.backup.olderThan must be a whole number of minutes, 0 or more (got %v)" .Values.jobs.backup.olderThan) -}}
{{- end -}}
{{- $minutes -}}
{{- end -}}

{{/*
Fails the render when jobs.backup is invalid. Renders nothing otherwise.
*/}}
{{- define "erpnext.backup.validate" -}}
{{- $b := .Values.jobs.backup -}}
{{- if not (has $b.mode (list "single" "all" "regex" "list")) -}}
{{- fail (printf "jobs.backup.mode must be one of single, all, regex, list (got %q)" (toString $b.mode)) -}}
{{- end -}}
{{- if eq $b.mode "single" -}}
{{- $_ := required "jobs.backup.siteName is required when jobs.backup.mode is \"single\"" $b.siteName -}}
{{- else if eq $b.mode "regex" -}}
{{- $_ := required "jobs.backup.sitesRegex is required when jobs.backup.mode is \"regex\"" $b.sitesRegex -}}
{{- else if eq $b.mode "list" -}}
{{- if not $b.sites }}{{ fail "jobs.backup.sites must not be empty when jobs.backup.mode is \"list\"" }}{{ end -}}
{{- end -}}
{{- if and (gt (include "erpnext.backup.olderThan" . | atoi) 0) (not $b.backupPath) -}}
{{- fail "jobs.backup.olderThan needs jobs.backup.backupPath: old backups are only removed from <backupPath>/<site>/" -}}
{{- end -}}
{{- if not (has ($b.concurrencyPolicy | default "Forbid") (list "Allow" "Forbid" "Replace")) -}}
{{- fail (printf "jobs.backup.concurrencyPolicy must be one of Allow, Forbid, Replace (got %q)" (toString $b.concurrencyPolicy)) -}}
{{- end -}}
{{- end -}}

{{/*
Environment of the backup container. Values that come from the user are passed here instead of
being pasted into the script, so the script reads them as data.
*/}}
{{- define "erpnext.backup.env" -}}
{{- $b := .Values.jobs.backup -}}
- name: BACKUP_PATH
  value: {{ $b.backupPath | default "" | quote }}
{{- if eq $b.mode "single" }}
- name: SITE_NAME
  value: {{ $b.siteName | quote }}
{{- else if eq $b.mode "regex" }}
- name: SITES_REGEX
  value: {{ $b.sitesRegex | quote }}
{{- else if eq $b.mode "list" }}
# One site per line.
- name: BACKUP_SITES
  value: {{ join "\n" (uniq $b.sites) | quote }}
{{- end }}
{{- end -}}

{{/*
Bash script of the backup job, shared by the backup CronJob and the one-shot backup Job.
Expects erpnext.backup.validate to have passed and the variables of erpnext.backup.env.
*/}}
{{- define "erpnext.backup.script" -}}
{{- $b := .Values.jobs.backup -}}
{{- $olderThan := include "erpnext.backup.olderThan" . | atoi -}}
# Backs up the sites selected by jobs.backup (mode {{ $b.mode }}), one after the other. Runs from the
# bench folder, the image's working directory. Site names, the regex and the backup path come from
# environment variables, so a quote or $(...) in them is data, not shell code.
# A failing site does not stop the others: each site gets an [OK] or [FAILED] line, a summary follows,
# and the job exits non-zero if any site failed or none was selected.

# bash runs as PID 1, which ignores SIGTERM unless it is trapped. On pod deletion or eviction, stop the
# running backup; the loop then reports the interrupted site, prints the summary and exits 143, instead
# of being killed without a summary when the grace period ends.
term=0
on_term() {
  # The kill below also reaches this shell and runs this handler again: do nothing the second time.
  # (The handler stays installed instead of being replaced by trap '' TERM, because commands started
  # after that would ignore SIGTERM too.)
  if [ "$term" = 1 ]; then return; fi
  term=1
  # Without job control every child shares this shell's process group, so this reaches bench and the
  # processes it started.
  kill -TERM 0 2>/dev/null || true
}
trap on_term TERM

list_sites() {
  {{- if eq $b.mode "single" }}
  printf '%s\n' "$SITE_NAME"
  {{- else if eq $b.mode "list" }}
  printf '%s\n' "$BACKUP_SITES"
  {{- else }}
  local site_dir site
  for site_dir in sites/*; do
    # Only folders that look like a frappe site.
    if [ -d "$site_dir" ] && [ -f "$site_dir/site_config.json" ]; then
      site=${site_dir#sites/}
      {{- if eq $b.mode "regex" }}
      if printf '%s\n' "$site" | grep -Eq -e "$SITES_REGEX"; then echo "$site"; fi
      {{- else }}
      echo "$site"
      {{- end }}
    fi
  done
  {{- end }}
}

ok=()
failed=()
cleanup_failed=()
incomplete_left=()
interrupted=""
# Number of sites handled so far. The sites after them are "Not started".
finished=0

# Prints "  <label>: N site(s): a b c" when at least one site is given.
print_sites() {
  local label="$1"
  shift
  if [ "$#" -gt 0 ]; then echo "  $label: $# site(s): $*"; fi
}
print_summary() {
  echo "Summary: ${#ok[@]} of ${#sites[@]} site(s) backed up"
  print_sites "Failed" "${failed[@]}"
  if [ -n "$interrupted" ]; then echo "  Interrupted: $interrupted"; fi
  print_sites "Not started" "${sites[@]:finished}"
  print_sites "Backed up, but removing old backups failed" "${cleanup_failed[@]}"
  print_sites "Incomplete backup folder left behind" "${incomplete_left[@]}"
}
stop_if_terminated() {
  if [ "$term" = 1 ]; then
    echo "[FAILED] Received SIGTERM, stopping"
    print_summary
    exit 143
  fi
}
{{- if $b.backupPath }}

# A backup folder holds this file while its backup runs. If the job is killed before it can tidy up
# (SIGKILL at the end of the grace period, node loss, an OOM kill of the whole container), the file
# shows that the folder is incomplete; the age-based cleanup removes such folders like any other.
INCOMPLETE_MARKER=BACKUP_INCOMPLETE
# State of the site being backed up, set in the loop below.
site_dir=""
site_dir_created=0
backup_dir=""
backup_dir_created=0

# Called when the current site's backup did not complete. Removes the backup folder this run created
# ($backup_dir: created with mkdir without -p, so it holds only this run's files), then
# <backupPath>/<site> if this run created it and it is now empty. Never touches anything else.
discard_backup_dir() {
  local site="$1"
  if [ "$backup_dir_created" = 1 ] && [ -n "$backup_dir" ] && [ "${backup_dir%/*}" = "$site_dir" ]; then
    if rm -rf -- "$backup_dir"; then
      echo "[$site] Removed the incomplete backup folder $backup_dir"
    else
      # rm may have removed the marker before it failed: write it again.
      if [ -d "$backup_dir" ]; then
        echo "Backup of $site by the backup job did not complete" > "$backup_dir/$INCOMPLETE_MARKER" 2>/dev/null
      fi
      echo "[WARN] $site: could not remove all of the incomplete backup folder $backup_dir (see the errors above)"
      incomplete_left+=("$site")
    fi
  fi
  backup_dir_created=0
  if [ "$site_dir_created" = 1 ]; then rmdir -- "$site_dir" 2>/dev/null || true; fi
  site_dir_created=0
}
{{- end }}
{{- if gt $olderThan 0 }}

# Removes the folders in $2 (<backupPath>/<site>) that are named like a backup of this job and are older
# than {{ $olderThan }} minutes, except $3, the backup just taken. find lists only entries directly inside $2
# (-mindepth 1 -maxdepth 1), so it never matches $2 itself, <backupPath> or anything outside $2.
# Returns non-zero when a folder could not be listed or removed.
remove_old_backups() {
  local site="$1" site_dir="$2" keep="$3" safe_site="$4" name_glob found dir code=0
  # -name must match the site part literally, even if it contains glob characters.
  name_glob=$(printf '%s' "$safe_site" | sed 's/[][*?\\]/\\&/g')
  found=$(find "$site_dir" -mindepth 1 -maxdepth 1 -type d \
    -name "[0-9][0-9]_[0-9][0-9]_[0-9][0-9][0-9][0-9]-[0-9][0-9]_[0-9][0-9]_[0-9][0-9]-$name_glob" \
    -mmin +{{ $olderThan }}) || code=$?
  while IFS= read -r dir; do
    if [ -z "$dir" ] || [ "$dir" = "$keep" ] || [ "${dir%/*}" != "$site_dir" ]; then continue; fi
    # Stop between folders on SIGTERM, so the job exits within the grace period.
    if [ "$term" = 1 ]; then return "$code"; fi
    if rm -rf -- "$dir"; then
      echo "[$site] Removed old backup $dir"
    else
      code=1
    fi
  done <<< "$found"
  return "$code"
}
{{- end }}
{{- if eq $b.mode "regex" }}

# grep exits 2 on an invalid regex, which would otherwise look like "no site matches".
printf '' | grep -Eq -e "$SITES_REGEX"
if [ "$?" -eq 2 ]; then
  echo "[FAILED] jobs.backup.sitesRegex is not a valid POSIX extended regex: $SITES_REGEX"
  exit 1
fi
{{- end }}

sites=()
while IFS= read -r site; do
  if [ -n "$site" ]; then sites+=("$site"); fi
done < <(list_sites)
if [ "${#sites[@]}" -eq 0 ]; then
  # A job that backs up nothing must not look successful (e.g. a sitesRegex typo or an empty sites volume).
  echo "[FAILED] No sites selected (jobs.backup.mode={{ $b.mode }}), nothing was backed up"
  exit 1
fi
{{- if $b.backupPath }}
echo "Backing up ${#sites[@]} site(s) into $BACKUP_PATH/<site>/<DD_MM_YYYY-HH_MM_SS>-<site>/ (dots in <site> replaced by _)"

# Sites whose names differ only in "." and "_" (a.b and a_b) would share <backupPath>/<site>/ and the
# backup file names, and each site's cleanup would remove the other's backups. Such sites are not
# backed up; shared_with[site] names the other site. Every site in sites/ is compared, not only the
# selected ones: an unselected site's backups may already be in that folder.
known_sites=("${sites[@]}")
for site_dir in sites/*; do
  if [ -d "$site_dir" ] && [ -f "$site_dir/site_config.json" ]; then known_sites+=("${site_dir#sites/}"); fi
done
declare -A folder_owner=() shared_with=()
for site in "${known_sites[@]}"; do
  key=${site//./_}
  owner=${folder_owner[$key]:-}
  if [ -z "$owner" ]; then
    folder_owner[$key]=$site
  elif [ "$owner" != "$site" ]; then
    shared_with[$site]=$owner
    shared_with[$owner]=$site
  fi
done
site_dir=""
{{- else }}
echo "Backing up ${#sites[@]} site(s) into bench's default folder (sites/<site>/private/backups/ unless the site config sets backup_path)"
{{- end }}

for site in "${sites[@]}"; do
  stop_if_terminated
  echo "[$site] Starting backup ($((finished + 1)) of ${#sites[@]})"
  # The site name becomes a folder name below, so it must not contain a /.
  if [[ $site == */* ]]; then
    echo "[FAILED] $site (not a valid site name: it contains /)"
    failed+=("$site")
    finished=$((finished + 1))
    continue
  fi
  args=(--site="$site" backup{{ if $b.withFiles }} --with-files{{ end }}{{ if $b.compress }} --compress{{ end }})
  {{- if $b.backupPath }}
  if [ -n "${shared_with[$site]:-}" ]; then
    echo "[FAILED] $site (not backed up: site ${shared_with[$site]} would share its backup folder $BACKUP_PATH/${site//./_}, because dots in site names become _)"
    failed+=("$site")
    finished=$((finished + 1))
    continue
  fi
  safe_site=${site//./_}
  site_dir="$BACKUP_PATH/$safe_site"
  site_dir_created=0
  if [ ! -d "$site_dir" ]; then site_dir_created=1; fi
  backup_dir="$site_dir/$(date +%d_%m_%Y-%H_%M_%S)-$safe_site"
  backup_dir_created=0
  # The backup folder itself is created without -p, so this fails if it already exists: the folder then
  # holds only this run's files and discard_backup_dir may remove it.
  if mkdir -p -- "$site_dir" && mkdir -- "$backup_dir"; then
    backup_dir_created=1
  fi
  if [ "$backup_dir_created" != 1 ] \
    || ! echo "Backup of $site by the backup job is incomplete or still running" > "$backup_dir/$INCOMPLETE_MARKER"; then
    echo "[FAILED] $site (could not create $backup_dir)"
    discard_backup_dir "$site"
    failed+=("$site")
    finished=$((finished + 1))
    continue
  fi
  args+=(--backup-path="$backup_dir")
  if [ "$term" = 1 ]; then discard_backup_dir "$site"; fi
  {{- end }}
  stop_if_terminated
  # bench runs in the background so that the SIGTERM trap runs at once instead of after bench ends.
  bench "${args[@]}" &
  bench_pid=$!
  # A SIGTERM that came after the check above but before bench started did not reach bench.
  if [ "$term" = 1 ]; then kill -TERM "$bench_pid" 2>/dev/null || true; fi
  code=0
  wait "$bench_pid" || code=$?
  if [ "$term" = 1 ]; then
    # SIGTERM may have interrupted the wait above (it then returns 143 while bench still runs): wait until
    # bench has ended, then once more for bench's own exit code. bash returns the remembered exit code
    # of a process that already ended; if it no longer knows the process (127), the first result stays.
    while kill -0 "$bench_pid" 2>/dev/null; do
      # 127: not a child of this shell (its PID was reused), so waiting for it would never block.
      wait "$bench_pid" 2>/dev/null
      if [ "$?" -eq 127 ]; then break; fi
    done
    code_after_term=0
    wait "$bench_pid" 2>/dev/null || code_after_term=$?
    if [ "$code_after_term" -ne 127 ]; then code=$code_after_term; fi
  fi
  finished=$((finished + 1))
  if [ "$code" -ne 0 ]; then
    {{- if $b.backupPath }}
    # frappe removes the files of a failed step only when Python raises an error, not when it is killed,
    # so the folder may hold a partial backup. Remove it, so it is not mistaken for the latest backup.
    discard_backup_dir "$site"
    {{- end }}
    if [ "$term" = 1 ]; then
      echo "[INTERRUPTED] $site (exit code $code)"
      interrupted=$site
    else
      echo "[FAILED] $site (exit code $code)"
      failed+=("$site")
    fi
    continue
  fi
  echo "[OK] $site"
  ok+=("$site")
  {{- if $b.backupPath }}
  if ! rm -f -- "$backup_dir/$INCOMPLETE_MARKER"; then
    echo "[WARN] $site: backed up, but $backup_dir/$INCOMPLETE_MARKER could not be removed, so the folder looks incomplete"
  fi
  {{- end }}
  {{- if gt $olderThan 0 }}
  stop_if_terminated
  if ! remove_old_backups "$site" "$site_dir" "$backup_dir" "$safe_site"; then
    echo "[WARN] $site: backed up, but removing its old backups from $site_dir failed (see the errors above)"
    cleanup_failed+=("$site")
  fi
  {{- end }}
done
stop_if_terminated

print_summary
if [ "${#failed[@]}" -gt 0 ]; then exit 1; fi
{{- end -}}

{{/*
Pod template of the backup CronJob and the one-shot backup Job.
*/}}
{{- define "erpnext.backup.podTemplate" -}}
spec:
  {{- with .Values.imagePullSecrets }}
  imagePullSecrets:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  serviceAccountName: {{ template "erpnext.serviceAccountName" . }}
  securityContext:
    {{- toYaml .Values.podSecurityContext | nindent 4 }}
  containers:
  - name: backup
    image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"
    imagePullPolicy: {{ .Values.image.pullPolicy }}
    command: ["bash", "-c"]
    args:
      - |
        {{- include "erpnext.backup.script" . | nindent 8 }}
    env:
      {{- include "erpnext.backup.env" . | nindent 6 }}
    resources:
      {{- toYaml .Values.jobs.backup.resources | nindent 6 }}
    securityContext:
      {{- toYaml .Values.securityContext | nindent 6 }}
    volumeMounts:
      - name: sites-dir
        mountPath: /home/frappe/frappe-bench/sites
      - name: logs
        mountPath: /home/frappe/frappe-bench/logs
  restartPolicy: Never
  volumes:
    - name: sites-dir
      {{- if .Values.persistence.worker.enabled }}
      persistentVolumeClaim:
        {{- if .Values.persistence.worker.existingClaim }}
        claimName: {{ .Values.persistence.worker.existingClaim }}
        {{- else }}
        claimName: {{ template "erpnext.fullname" . }}
        {{- end }}
        readOnly: false
      {{- else }}
      emptyDir: {}
      {{- end }}
    - name: logs
      {{- if .Values.persistence.logs.enabled }}
      persistentVolumeClaim:
        {{- if .Values.persistence.logs.existingClaim }}
        claimName: {{ .Values.persistence.logs.existingClaim }}
        {{- else }}
        claimName: {{ template "erpnext.fullname" . }}-logs
        {{- end }}
        readOnly: false
      {{- else }}
      emptyDir: {}
      {{- end }}
  {{- with .Values.jobs.backup.nodeSelector }}
  nodeSelector:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with .Values.jobs.backup.affinity }}
  affinity:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with .Values.jobs.backup.tolerations }}
  tolerations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
{{- end -}}

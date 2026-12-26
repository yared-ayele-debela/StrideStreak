#!/usr/bin/env bash
# Nightly MySQL backup to S3 with automatic retention pruning.
# Requires env vars: DB_HOST, DB_PORT, DB_DATABASE, DB_USERNAME, DB_PASSWORD,
# BACKUP_S3_BUCKET, BACKUP_S3_PREFIX (default: backups/mysql), BACKUP_RETENTION_DAYS (default: 30)
set -euo pipefail

: "${DB_HOST:?DB_HOST is required}"
: "${DB_DATABASE:?DB_DATABASE is required}"
: "${DB_USERNAME:?DB_USERNAME is required}"
: "${DB_PASSWORD:?DB_PASSWORD is required}"
: "${BACKUP_S3_BUCKET:?BACKUP_S3_BUCKET is required}"

DB_PORT="${DB_PORT:-3306}"
S3_PREFIX="${BACKUP_S3_PREFIX:-backups/mysql}"
RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-30}"
TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
FILENAME="${DB_DATABASE}_${TIMESTAMP}.sql.gz"
TMP_FILE="/tmp/${FILENAME}"

trap 'rm -f "${TMP_FILE}"' EXIT

MYSQL_PWD="${DB_PASSWORD}" mysqldump \
    --host="${DB_HOST}" \
    --port="${DB_PORT}" \
    --user="${DB_USERNAME}" \
    --single-transaction \
    --quick \
    --routines \
    --triggers \
    --set-gtid-purged=OFF \
    "${DB_DATABASE}" | gzip -9 > "${TMP_FILE}"

aws s3 cp "${TMP_FILE}" "s3://${BACKUP_S3_BUCKET}/${S3_PREFIX}/${FILENAME}" \
    --sse AES256 \
    --storage-class STANDARD_IA

# Prune backups older than RETENTION_DAYS
CUTOFF_DATE="$(date -u -d "-${RETENTION_DAYS} days" +%Y-%m-%d 2>/dev/null || date -u -v-"${RETENTION_DAYS}"d +%Y-%m-%d)"
aws s3 ls "s3://${BACKUP_S3_BUCKET}/${S3_PREFIX}/" | while read -r line; do
    FILE_DATE="$(echo "${line}" | awk '{print $1}')"
    FILE_NAME="$(echo "${line}" | awk '{print $4}')"
    if [ -n "${FILE_NAME}" ] && [[ "${FILE_DATE}" < "${CUTOFF_DATE}" ]]; then
        aws s3 rm "s3://${BACKUP_S3_BUCKET}/${S3_PREFIX}/${FILE_NAME}"
    fi
done

echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Backup uploaded: s3://${BACKUP_S3_BUCKET}/${S3_PREFIX}/${FILENAME}"

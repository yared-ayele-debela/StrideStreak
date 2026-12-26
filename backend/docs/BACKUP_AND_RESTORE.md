# MySQL Backup & Restore Runbook

## Nightly Automated Backups to S3
The script `docker/scripts/backup-mysql-to-s3.sh` performs a consistent, non-blocking InnoDB snapshot (`--single-transaction --quick --routines --triggers`), compresses with `gzip -9`, encrypts at rest (`--sse AES256`) in S3 `STANDARD_IA`, and deletes archives older than `BACKUP_RETENTION_DAYS` (default `30`).

### Cron Entry (Host or Backup Sidecar)
```cron
0 2 * * * /usr/local/bin/backup-mysql-to-s3.sh >> /var/log/stridestreak-backup.log 2>&1
```

## Restore Procedure
1. **Put API in maintenance mode** (to halt writes & queue workers cleanly):
   ```bash
   docker compose -f docker-compose.prod.yml exec app php artisan down
   ```
2. **Download the desired backup archive from S3**:
   ```bash
   aws s3 ls s3://${BACKUP_S3_BUCKET}/backups/mysql/
   aws s3 cp s3://${BACKUP_S3_BUCKET}/backups/mysql/stridestreak_20261221T020000Z.sql.gz /tmp/restore.sql.gz
   ```
3. **Verify archive integrity**:
   ```bash
   gzip -t /tmp/restore.sql.gz
   ```
4. **Restore into target MySQL instance**:
   ```bash
   gunzip -c /tmp/restore.sql.gz | MYSQL_PWD="${DB_PASSWORD}" mysql \
     --host="${DB_HOST}" --port="${DB_PORT:-3306}" --user="${DB_USERNAME}" "${DB_DATABASE}"
   ```
5. **Re-run pending migrations, flush stale Redis caches, and resume traffic**:
   ```bash
   docker compose -f docker-compose.prod.yml exec app php artisan migrate --force
   docker compose -f docker-compose.prod.yml exec app php artisan cache:clear
   docker compose -f docker-compose.prod.yml exec app php artisan up
   ```
6. **Clean up local temporary dump**:
   ```bash
   rm -f /tmp/restore.sql.gz
   ```

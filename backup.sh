#!/bin/bash

BACKUP_DIR="/backup"
DATE=$(date +%F)
OUT="/tmp/container3_${DATE}.sql"
ARCHIVE="$BACKUP_DIR/container3_${DATE}.tar.gz"
CONTAINER="mariadb3"
DB_PASS="ReadonlyPass"

# 1. Run mysqldump inside the container to /tmp
podman exec $CONTAINER mariadb-dump -u readonly -p$DB_PASS --all-databases > "$OUT"

# 2. Compress and encrypt the SQL file (needs sudo for /backup)
sudo openssl enc -aes-256-cbc -salt -pbkdf2 -in "$OUT" -out "$ARCHIVE" -pass pass:StrongEncryptPass

# 3. Remove the temp SQL file
sudo rm "$OUT"

# 4. Set permissions
sudo chmod 600 "$ARCHIVE"
sudo chown root:root "$ARCHIVE"

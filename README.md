# MariaDB Multi-Master Replication Setup with Podman

## Project Overview

This project demonstrates a complete MariaDB database administration setup featuring:
- **3 MariaDB containers** running in rootless Podman
- **Multi-master replication** topology
- **Encrypted storage** with LUKS encryption
- **Database-level encryption** at rest
- **Automated backup system** with encryption
- **Security hardening** and user management

## Architecture

The setup consists of three MariaDB 11.4 containers running on Oracle Linux UEK:

```
┌─────────────────────────────────────────────────────────────────┐
│                    Oracle Linux UEK VM                          │
│                  Hostname: qst-dbadmin.local                    │
├─────────────────────────────────────────────────────────────────┤
│  Encrypted Partitions (LUKS):                                  │
│  • /container (3GB) - Database storage                         │
│  • /backup (2GB) - Backup storage                              │
└─────────────────────────────────────────────────────────────────┘
```

### MariaDB Replication Topology

![MariaDB Replication Diagram](replication-diagram.svg)

*See also: [replication-topology.txt](replication-topology.txt) for a text-based diagram*

The replication follows this pattern:
- **MariaDB1** (Port 3307) ↔ **MariaDB2** (Port 3308) - Bi-directional replication
- **MariaDB2** (Port 3308) → **MariaDB3** (Port 3309) - Master-Slave replication
- **GTID-based replication** for consistency and automatic failover

## Project Structure

```
dbadmin/
├── README.md                    # This documentation
├── replication-diagram.svg      # Visual replication topology (SVG)
├── replication-topology.txt     # Text-based replication diagram
├── backup.sh                   # Automated backup script
├── backup-output/               # Encrypted backup files
│   └── container3_2025-08-03.tar.gz
├── config-files/               # MariaDB configuration files
│   ├── my1.config              # MariaDB1 configuration
│   ├── my2.config              # MariaDB2 configuration
│   └── my3.config              # MariaDB3 configuration
├── yml-files/                  # Docker Compose YAML files
│   ├── mariadb1.yml            # MariaDB1 container definition
│   ├── mariadb2.yml            # MariaDB2 container definition
│   └── mariadb3.yml            # MariaDB3 container definition
└── screenshots/                # Evidence screenshots
    ├── encripted db.png        # Database encryption status
    ├── logs_mariadb2.png       # MariaDB2 logging configuration
    ├── slave_status_mariadb1.png  # Replication status on MariaDB1
    ├── slave_staus_mariadb3.png   # Replication status on MariaDB3
    └── users_mariadb1.png      # User management on MariaDB1
```

## Implementation Details

### 1. System Configuration

**Operating System**: Oracle Linux UEK 9 (Minimal Installation)
- Hostname: `qst-dbadmin.local`
- Root user with administrative privileges
- Restricted user `dbadmin` for container management

**Disk Partitioning**:
- `/` (root): 5GB ext4
- `/container`: 3GB ext4 (LUKS encrypted)
- `/backup`: 2GB ext4 (LUKS encrypted)

### 2. Security Features

#### Disk Encryption
- **LUKS encryption** on both `/container` and `/backup` partitions
- Automatic mounting at boot with passphrase protection
- Keys managed through `/etc/crypttab` and `/etc/fstab`

#### Database Encryption
- **InnoDB encryption at rest** enabled on all containers
- Encrypted tables, logs, and temporary tables
- File-based key management with AES_CBC encryption
- Automatic key rotation configured

#### User Security
- Rootless Podman containers running as `dbadmin` user
- Separate database users with role-based access:
  - `admin`: Full privileges on test databases
  - `readonly`: Select-only access for backups
  - `repl`: Replication-specific user

### 3. Database Configuration

#### MariaDB Settings
- **Version**: MariaDB 11.4
- **Storage Engine**: InnoDB with compression (zlib)
- **Binary Logging**: Mixed format for optimal replication
- **GTID**: Strict mode enabled for consistency
- **Security**: `local_infile` disabled

#### Replication Configuration
Each MariaDB instance has unique settings:

| Container | Server ID | Port | Role | Databases |
|-----------|-----------|------|------|-----------|
| MariaDB1  | 1         | 3307 | Master/Slave | test1, test2 |
| MariaDB2  | 2         | 3308 | Master/Slave | test1, test2 |
| MariaDB3  | 3         | 3309 | Slave        | test1, test2 |

### 4. Container Management

All containers are managed using **Podman Compose** with the following features:
- **Named volumes** for persistent data storage
- **Custom configuration** mounting via bind mounts
- **Encryption key files** mounted read-only
- **SELinux compatibility** with `:z` flag on volumes

### 5. Backup System

#### Automated Backup Script (`backup.sh`)
- **Source**: MariaDB3 (readonly replica)
- **Method**: `mariadb-dump` with all databases
- **Encryption**: AES-256-CBC with PBKDF2 key derivation
- **Storage**: Encrypted tar.gz files in `/backup` partition
- **Permissions**: Root-only access (600)
- **Scheduling**: Daily execution via cron

#### Backup Process
1. Extract data from MariaDB3 using readonly user
2. Compress SQL dump to temporary file
3. Encrypt with OpenSSL using strong passphrase
4. Store in encrypted backup partition
5. Clean up temporary files
6. Set restrictive permissions

## Screenshots Evidence

### 1. Database Encryption Status
![Database Encryption](screenshots/encripted%20db.png)
*Shows InnoDB encryption settings and status*

### 2. MariaDB2 Logging Configuration
![MariaDB2 Logs](screenshots/logs_mariadb2.png)
*Displays binary logging and replication configuration*

### 3. Replication Status - MariaDB1
![MariaDB1 Slave Status](screenshots/slave_status_mariadb1.png)
*Shows slave status and replication health on MariaDB1*

### 4. Replication Status - MariaDB3
![MariaDB3 Slave Status](screenshots/slave_staus_mariadb3.png)
*Displays slave status and replication lag on MariaDB3*

### 5. User Management - MariaDB1
![MariaDB1 Users](screenshots/users_mariadb1.png)
*Shows database users and their privileges*

## Usage Instructions

### Starting the Environment

1. **Boot the VM** and enter LUKS passphrases for encrypted partitions
2. **Switch to dbadmin user**:
   ```bash
   su - dbadmin
   ```
3. **Start all MariaDB containers**:
   ```bash
   podman-compose -f mariadb1.yml up -d
   podman-compose -f mariadb2.yml up -d
   podman-compose -f mariadb3.yml up -d
   ```

### Monitoring Replication

Check replication status on any container:
```bash
podman exec -it mariadb1 mariadb -u root -p
```
```sql
SHOW SLAVE STATUS\G
SHOW MASTER STATUS;
```

### Running Backups

Execute the backup script manually:
```bash
sudo /home/dbadmin/backup.sh
```

Check backup files:
```bash
sudo ls -la /backup/
```

### Accessing Databases

Connect to any MariaDB instance:
```bash
# MariaDB1 (Master)
podman exec -it mariadb1 mariadb -u admin -p

# MariaDB2 (Master/Slave)
podman exec -it mariadb2 mariadb -u admin -p

# MariaDB3 (Slave - readonly recommended)
podman exec -it mariadb3 mariadb -u readonly -p
```

## Security Considerations

1. **Strong Passwords**: All passwords should be changed from defaults
2. **Network Security**: Containers communicate via host networking
3. **File Permissions**: Backup files are root-only accessible
4. **Encryption Keys**: Securely manage LUKS and database encryption keys
5. **User Privileges**: Follow principle of least privilege
6. **Regular Updates**: Keep MariaDB and system packages updated

## Troubleshooting

### Replication Issues
- Check `SHOW SLAVE STATUS\G` for error messages
- Verify network connectivity between containers
- Ensure GTID consistency across all instances

### Container Startup Problems
- Verify encrypted partitions are mounted
- Check Podman rootless configuration
- Ensure configuration files are properly mounted

### Backup Failures
- Verify readonly user has proper permissions
- Check available disk space in `/backup`
- Validate encryption passphrase

## Future Enhancements

1. **SSL/TLS encryption** for client connections
2. **Monitoring and alerting** with Prometheus/Grafana
3. **Automated failover** with Keepalived or similar
4. **Point-in-time recovery** capabilities
5. **Performance tuning** based on workload analysis

---

**Project Completed**: August 3, 2025  
**Environment**: Oracle Linux UEK 9 with Podman  
**MariaDB Version**: 11.4  
**Security**: LUKS + InnoDB encryption + Rootless containers

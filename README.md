# automated User Management

A lightweight Bash shell script (`user_manager.sh`) built to streamline and automate routine Linux user, group, and permission administration tasks on Ubuntu-based systems.

## Overview
Manual user administration using repetitive `useradd`, `usermod`, and `chown` commands can be time-consuming and prone to human error. This script consolidates standard account lifecycle operations into a single automated workflow, ensuring consistent home directory creation, group assignments, and access policies.

## Features
- **Automated User Provisioning:** Creates new local user accounts with `/home` directories and default login shells (`/bin/bash`).
- **Group & Privilege Management:** Adds or removes users from secondary groups and configures `sudo` privileges cleanly.
- **Account Lifecycle & Cleanup:** Safely locks, unlocks, or deletes user accounts along with their associated home directories and mail spools.
- **Credential & Permission Standardization:** Enforces initial password configuration and sets standard ownership and directory permissions.
- **Action Logging:** Records user management operations for basic auditing and troubleshooting.

## Prerequisites
- Ubuntu 20.04 / 22.04 / 24.04 LTS (or any Debian-based Linux distribution)
- Bash shell (`bash` 4.0+)
- Root or `sudo` privileges

## Installation & Usage
1. Clone the repository:
   ```bash
   git clone [https://github.com/pranjalmehta69/automated-user-management.git](https://github.com/pranjalmehta69/automated-user-management.git)
   cd automated-user-management
Team members: Pranjal mehta
              Pranjal singh
              Prakhar kumar singh
              Prateek
              
   

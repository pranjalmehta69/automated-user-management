#!/bin/bash

# ==============================================================================
# Project: Automated User & Group Management Script
# Description: Automates user/group lifecycle, password policies, permissions,
#              syslog auditing, activity reporting, and email alerts.
# ==============================================================================

LOG_TAG="USER_MGMT_SCRIPT"
REPORT_DIR="./reports"
ADMIN_EMAIL="admin@localhost"

# Ensure the script is run with root/sudo privileges
if [[ $EUID -ne 0 ]]; then
   echo "Error: This script must be run as root (use sudo ./user_manager.sh)."
   exit 1
fi

mkdir -p "$REPORT_DIR"

# Helper function for logging actions to syslog and terminal
log_action() {
    local message="$1"
    logger -t "$LOG_TAG" "$message"
    echo "[LOGGED]: $message"
}

# Helper function for email alerts (falls back gracefully if mailutils isn't configured)
send_alert() {
    local subject="$1"
    local body="$2"
    if command -v mail &> /dev/null; then
        echo "$body" | mail -s "$subject" "$ADMIN_EMAIL" 2>/dev/null
    fi
}

# 1. Create User with Password Policy & Workspace Permissions
create_user() {
    read -p "Enter new username: " username
    if id "$username" &>/dev/null; then
        echo "Error: User '$username' already exists."
        return 1
    fi

    read -p "Enter primary/secondary group (leave blank for default): " groupname
    if [[ -n "$groupname" ]]; then
        if ! getent group "$groupname" >/dev/null; then
            groupadd "$groupname"
            log_action "Created new group: $groupname"
        fi
        useradd -m -s /bin/bash -G "$groupname" "$username"
    else
        useradd -m -s /bin/bash "$username"
    fi

    if [[ $? -ne 0 ]]; then
        echo "Error: Failed to create user '$username'."
        return 1
    fi

    # Set password securely
    echo "Set password for $username:"
    passwd "$username"

    # Enforce Password Policy (Expire every 90 days, warn 7 days prior)
    chage -M 90 -W 7 "$username"
    
    # Secure home directory permissions (Owner: rwx, Group: rx, Others: none)
    chmod 750 "/home/$username"
    chown -R "$username":"$username" "/home/$username"

    log_action "Created user '$username', enforced 90-day password policy, and set 750 permissions on /home/$username."
    send_alert "New User Created: $username" "User $username was created on $(hostname) at $(date)."
}

# 2. Modify User (Add to Group / Lock / Unlock / Force Password Reset)
modify_user() {
    read -p "Enter username to modify: " username
    if ! id "$username" &>/dev/null; then
        echo "Error: User '$username' does not exist."
        return 1
    fi

    echo "1) Add user to a group"
    echo "2) Lock user account"
    echo "3) Unlock user account"
    echo "4) Force password change on next login"
    read -p "Choose modification [1-4]: " mod_choice

    case $mod_choice in
        1)
            read -p "Enter group name: " grp
            groupadd -f "$grp"
            usermod -aG "$grp" "$username"
            log_action "Added user '$username' to group '$grp'."
            ;;
        2)
            usermod -L "$username"
            log_action "Locked account for user '$username'."
            ;;
        3)
            usermod -U "$username"
            log_action "Unlocked account for user '$username'."
            ;;
        4)
            chage -d 0 "$username"
            log_action "Forced password reset on next login for '$username'."
            ;;
        *)
            echo "Invalid option."
            ;;
    esac
}

# 3. Manage Directory/File Permissions & Ownership
manage_permissions() {
    read -p "Enter target file or directory path: " target_path
    if [[ ! -e "$target_path" ]]; then
        echo "Error: Path '$target_path' does not exist."
        return 1
    fi

    read -p "Enter owner (user:group): " owner_group
    read -p "Enter permissions (e.g., 750 or 644): " perms

    chown -R "$owner_group" "$target_path" && chmod -R "$perms" "$target_path"
    if [[ $? -eq 0 ]]; then
        log_action "Updated ownership to '$owner_group' and permissions to '$perms' on '$target_path'."
    else
        echo "Error: Failed to update permissions or ownership."
    fi
}

# 4. Delete User & Optionally Archive Home Directory
delete_user() {
    read -p "Enter username to delete: " username
    if ! id "$username" &>/dev/null; then
        echo "Error: User '$username' does not exist."
        return 1
    fi

    read -p "Backup home directory before deletion? (y/n): " backup_choice
    if [[ "$backup_choice" == "y" || "$backup_choice" == "Y" ]]; then
        tar -czf "${REPORT_DIR}/${username}_backup_$(date +%F).tar.gz" "/home/$username" 2>/dev/null
        log_action "Backed up /home/$username to $REPORT_DIR."
    fi

    userdel -r "$username" 2>/dev/null
    log_action "Deleted user '$username' and removed home directory."
    send_alert "User Deleted: $username" "User $username was deleted from $(hostname) at $(date)."
}

# 5. Group Management (Create / Delete Group)
manage_groups() {
    echo "1) Create Group"
    echo "2) Delete Group"
    read -p "Choose option [1-2]: " grp_opt
    read -p "Enter group name: " grp_name

    if [[ "$grp_opt" == "1" ]]; then
        groupadd "$grp_name" && log_action "Created group '$grp_name'."
    elif [[ "$grp_opt" == "2" ]]; then
        groupdel "$grp_name" && log_action "Deleted group '$grp_name'."
    else
        echo "Invalid choice."
    fi
}

# 6. Generate Activity & Audit Report
generate_report() {
    local report_file="${REPORT_DIR}/user_activity_report_$(date +%Y%m%d_%H%M%S).txt"
    {
        echo "======================================================"
        echo "SYSTEM USER ACTIVITY & AUDIT REPORT"
        echo "Generated On: $(date)"
        echo "Hostname: $(hostname)"
        echo "======================================================"
        echo -e "\n--- 1. CURRENTLY LOGGED-IN USERS (who) ---"
        who
        echo -e "\n--- 2. RECENT LOGIN HISTORY (last -n 10) ---"
        last -n 10
        echo -e "\n--- 3. STANDARD SYSTEM USERS (UID >= 1000) ---"
        awk -F: '$3 >= 1000 && $1 != "nobody" {print "User:", $1, "| UID:", $3, "| Home:", $6}' /etc/passwd
        echo -e "\n--- 4. RECENT SCRIPT AUDIT LOGS ---"
        grep "$LOG_TAG" /var/log/syslog | tail -n 15
    } > "$report_file"

    echo "Report successfully generated at: $report_file"
    cat "$report_file"
    log_action "Generated user activity report: $report_file"
}

# Main Interactive Menu
while true; do
    echo -e "\n========================================="
    echo "   AUTOMATED USER MANAGEMENT SYSTEM"
    echo "========================================="
    echo "1. Create User (with Policy & Permissions)"
    echo "2. Modify User (Groups / Lock / Password)"
    echo "3. Set File/Directory Permissions (chown/chmod)"
    echo "4. Delete User (with Optional Backup)"
    echo "5. Create / Delete Group"
    echo "6. Generate User Activity & Audit Report"
    echo "7. Exit"
    echo "========================================="
    read -p "Select an option [1-7]: " choice

    case $choice in
        1) create_user ;;
        2) modify_user ;;
        3) manage_permissions ;;
        4) delete_user ;;
        5) manage_groups ;;
        6) generate_report ;;
        7) echo "Exiting..."; exit 0 ;;
        *) echo "Invalid option. Please choose between 1 and 7." ;;
    esac
done

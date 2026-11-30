#!/usr/bin/env bash

#
# credentials.sh - passwords for new accounts.
#
#   generate_password          random 12-character password
#   hash_password "pw"         salted SHA-512 crypt hash (what /etc/shadow stores)
#   lookup_password_hash USER  hash from the hardcoded password_hashes.sh (1 if none)
#   record_credential U PW     append a "username  password" row to the list
#
# HOW LOGIN WORKS: users are given their pre-generated password. We store only
# its HASH in the code (password_hashes.sh) and hand that hash to the system
# with `chpasswd -e`. Linux itself (PAM + /etc/shadow) then checks the password
# at login, so n ocustom login check is needed and no plaintext is in the code.
#
# Needs SCRIPT_DIR to be set by whoever sources this file.

readonly PASSWORD_LENGTH=12
# Hardcoded hashes live in password_hashes.sh (made by make_passwords.sh). It
# defines _password_hash_table(), which prints one "username:hash" per line.
# If the file i smissing, everyone just gets the random-password falback.  
# shellcheck source=/dev/null
[[ -r ${SCRIPT_DIR}/password_hashes.sh ]] && source "${SCRIPT_DIR}/password_hashes.sh"

# Runtime list, only used for people who do NOT have a pre-generated hash
# (e.g. someone added by hand with menu option 2).
readonly CREDENTIALS_FILE="/root/halberd_new_credentials.txt"


# 12 random characters from /dev/urandom, guaranteed to contain at leats one
# lowercase letter, one uppercase letter and one digit.
generate_password() {
    local LC_ALL=C pw
    while true; do
        pw=$(tr -dc 'A-Za-z0-9@#%+=_' < /dev/urandom | head -c "$PASSWORD_LENGTH")
        if (( ${#pw} == PASSWORD_LENGTH )) \
           && [[ $pw =~ [a-z] && $pw =~ [A-Z] && $pw =~ [0-9] ]]; then
            break
        fi
    done
    printf '%s' "$pw"
}


# Salted SHA-512 hash ($6$...). Password goes in on stdin, never on a command line.
hash_password() {
    if command -v openssl &>/dev/null; then
        printf '%s' "$1" | openssl passwd -6 -stdin
    elif command -v mkpasswd &>/dev/null; then
        printf '%s' "$1" | mkpasswd -m sha-512 -s
    else
        echo "ERROR: need openssl (or mkpasswd) to hash passwords." >&2
        return 1
    fi
}


# The table has one "username:hash" per line. Hashes never contain ':'.
lookup_password_hash() {
    local want="$1" user hash
    declare -F _password_hash_table &>/dev/null || return 1
    while IFS=: read -r user hash; do
        if [[ $user == "$want" && -n $hash ]]; then
            printf '%s' "$hash"
            return 0
        fi
    done < <(_password_hash_table)
    return 1
}


# Append one row to the credentials list: username | password.
record_credential() {
    local username="$1" password="$2"

    if [[ ! -f $CREDENTIALS_FILE ]]; then
        : > "$CREDENTIALS_FILE"
        chmod 600 "$CREDENTIALS_FILE"      # plaintext passwords: owner only
        printf '%-32s %s\n' "USERNAME" "PASSWORD" >> "$CREDENTIALS_FILE"
    fi
    printf '%-32s %s\n' "$username" "$password" >> "$CREDENTIALS_FILE"
} 

#!/bin/bash

# --- 0. Automated Dependency Check & Install ---
echo "-------------------------------------------------------"
echo "    Checking dependencies..."
echo "-------------------------------------------------------"

if ! command -v jq &>/dev/null; then
    echo "[i] jq not found. Installing jq..."
    apt-get update -qq && apt-get install -y -qq jq
    if ! command -v jq &>/dev/null; then
        echo "[✘] ERROR: Failed to install jq. Please install it manually: apt install jq"
        exit 1
    fi
    echo "[✓] jq installed successfully."
else
    echo "[✓] jq is already installed."
fi

if ! command -v mail &>/dev/null; then
    echo "[i] mail (mailutils) not found. Installing mailutils..."
    apt-get update -qq && apt-get install -y -qq mailutils
    if ! command -v mail &>/dev/null; then
        echo "[!] WARNING: Failed to install mailutils. Email report will not work."
    else
        echo "[✓] mailutils installed successfully."
    fi
else
    echo "[✓] mail is already installed."
fi

if ! command -v curl &>/dev/null; then
    echo "[i] curl not found. Installing curl..."
    apt-get update -qq && apt-get install -y -qq curl
fi

if ! command -v qmrestore &>/dev/null; then
    echo "[✘] ERROR: qmrestore not found. This script must run on a Proxmox VE node."
    exit 1
fi

echo "[✓] All dependencies satisfied."
echo ""

# --- 1. Automated Node Detection ---
PVE_NODE=$(hostname)
PVE_URL="https://localhost:8006/api2/json"
TOKEN_FILE="/root/.pve_api_token"

echo "-------------------------------------------------------"
echo "    Proxmox Restore Utility - Node: $PVE_NODE"
echo "-------------------------------------------------------"

# --- 2. Interactive Email Setup ---
read -p "Enter the Email Address for the report: " EMAIL_RECEIVER

# --- 3. Security & Token Check ---
if [ ! -f "$TOKEN_FILE" ]; then
    echo -e "\n[✘] ERROR: Token file not found at $TOKEN_FILE"
    echo "-------------------------------------------------------"
    echo "To fix this, please run the following command as root:"
    echo "echo 'root@pam!restore-script=SECRET' > $TOKEN_FILE"
    echo "chmod 600 $TOKEN_FILE"
    echo "-------------------------------------------------------"
    exit 1
fi

API_TOKEN=$(cat "$TOKEN_FILE")

# --- 4. List & Select PBS Storage ---
echo -e "\n--- Fetching PBS Storages from PVE ---"
storage_json=$(curl -s -k -H "Authorization: PVEAPIToken=$API_TOKEN" "$PVE_URL/storage")

# Validate API connection
if [[ $(echo "$storage_json" | jq -r '.data') == "null" ]]; then
    echo "[✘] API Connection Failed. Check your Token ID and Secret."
    exit 1
fi

mapfile -t pbs_list < <(echo "$storage_json" | jq -r '.data[] | select(.type == "pbs") | .storage')

if [ ${#pbs_list[@]} -eq 0 ]; then
    echo "[✘] No Proxmox Backup Server storage found."
    exit 1
fi

echo "Select your PBS Datastore:"
for i in "${!pbs_list[@]}"; do
    echo "[$i] ${pbs_list[$i]}"
done
read -p "Enter number: " STORAGE_INDEX
SELECTED_STORAGE=${pbs_list[$STORAGE_INDEX]}

# --- 4b. Show PBS Datastore Content ---
echo ""
echo "======================================================="
echo "   Content of PBS Datastore: $SELECTED_STORAGE"
echo "======================================================="

content_json=$(curl -s -k -H "Authorization: PVEAPIToken=$API_TOKEN" \
    "$PVE_URL/nodes/$PVE_NODE/storage/$SELECTED_STORAGE/content")

content_count=$(echo "$content_json" | jq -r '.data | length' 2>/dev/null)

if [[ -z "$content_count" || "$content_count" == "null" || "$content_count" == "0" ]]; then
    echo "[!] No content found in datastore '$SELECTED_STORAGE' (or API returned no data)."
else
    echo "Total backup items found: $content_count"
    echo ""
    printf "%-4s %-8s %-8s %-22s %-10s %s\n" "#" "VMID" "TYPE" "DATE (LOCAL)" "SIZE" "VOLID"
    printf "%-4s %-8s %-8s %-22s %-10s %s\n" "---" "------" "------" "--------------------" "--------" "-----"

    # Extraemos los datos con jq a líneas tabuladas para recorrerlas en bash
    mapfile -t content_lines < <(echo "$content_json" | jq -r '
        .data[] |
        [
            (.vmid // "-"),
            (.content // .format // "-"),
            (.ctime // "-"),
            (.size // 0),
            (.volid // "-")
        ] | @tsv
    ')

    idx=0
    for line in "${content_lines[@]}"; do
        vmid=$(echo "$line" | cut -f1)
        ctype=$(echo "$line" | cut -f2)
        ctime=$(echo "$line" | cut -f3)
        csize=$(echo "$line" | cut -f4)
        volid=$(echo "$line" | cut -f5)

        # Convertir timestamp epoch a fecha local si aplica
        if [[ "$ctime" =~ ^[0-9]+$ ]] && [ "$ctime" -gt 0 ]; then
            local_time=$(date -d "@$ctime" +"%Y-%m-%d %I:%M:%S %p")
        else
            local_time="—"
        fi

        # Formatear tamaño legible
        if [[ "$csize" =~ ^[0-9]+$ ]] && [ "$csize" -gt 0 ]; then
            size_h=$(numfmt --to=iec --suffix=B "$csize" 2>/dev/null || echo "${csize}B")
        else
            size_h="—"
        fi

        printf "%-4s %-8s %-8s %-22s %-10s %s\n" "[$idx]" "$vmid" "$ctype" "$local_time" "$size_h" "$volid"
        ((idx++))
    done
fi

echo "======================================================="
echo ""

# --- 5. List & Select Backup Snapshot (Local Time) ---
read -p "Enter the ORIGINAL VM ID to restore (e.g., 101): " ORIGINAL_VM_ID
echo "--- Searching for VM $ORIGINAL_VM_ID snapshots in $SELECTED_STORAGE ---"

mapfile -t snapshots < <(echo "$content_json" | jq -r --arg vmid "$ORIGINAL_VM_ID" '.data[] | select(.volid | contains("vm/" + $vmid + "/")) | .volid')

if [ ${#snapshots[@]} -eq 0 ]; then
    echo "[✘] No snapshots found for VM $ORIGINAL_VM_ID."
    exit 1
fi

echo "Select the snapshot to RESTORE (Local Time):"
for i in "${!snapshots[@]}"; do
    utc_raw=$(echo "${snapshots[$i]}" | grep -oP '\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z')
    local_time=$(date -d "$utc_raw" +"%Y-%m-%d %I:%M:%S %p")
    echo "[$i] $local_time -- (${snapshots[$i]})"
done

read -p "Enter number: " SNAP_INDEX
SELECTED_SNAP=${snapshots[$SNAP_INDEX]}

# --- 6. Elegir VMID de destino ---
echo -e "\n[?] You can restore this backup with a NEW VM ID (useful for clusters)."
read -p "Enter the NEW VM ID for the destination (or press ENTER to keep $ORIGINAL_VM_ID): " NEW_VM_ID

# Si el usuario presiona Enter, usamos el ID original
if [ -z "$NEW_VM_ID" ]; then
    TARGET_VM_ID=$ORIGINAL_VM_ID
    echo "[i] Using original VM ID: $TARGET_VM_ID"
else
    TARGET_VM_ID=$NEW_VM_ID
    echo "[i] Restoring to NEW VM ID: $TARGET_VM_ID"
fi

# --- 7. Confirmation & Execution ---
echo -e "\n[!] WARNING: This will restore the backup to VM ID $TARGET_VM_ID"
read -p "Type 'yes' to confirm: " CONFIRM

if [[ "$CONFIRM" == "yes" ]]; then
    START_TIME=$(date)
    echo "[+] Starting restore process... this may take some time."

    # Quitamos --unique 0 porque si restauramos a un ID nuevo, queremos que Proxmox lo maneje de forma estándar
    if qmrestore "$SELECTED_SNAP" "$TARGET_VM_ID" --force 1; then
        STATUS="SUCCESS"
        ICON="[✓]"
    else
        STATUS="FAILED"
        ICON="[✘]"
    fi
    END_TIME=$(date)

    # --- 8. Send Email Report ---
    echo "Sending email report to $EMAIL_RECEIVER..."
    echo -e "Restore Report for VM\n\nOriginal VM ID: $ORIGINAL_VM_ID\nRestored to VM ID: $TARGET_VM_ID\nStatus: $STATUS\nNode: $PVE_NODE\nSnapshot: $SELECTED_SNAP\nStorage: $SELECTED_STORAGE\nStarted: $START_TIME\nFinished: $END_TIME" | mail -s "Proxmox Restore $STATUS: VM $TARGET_VM_ID" "$EMAIL_RECEIVER"

    echo "$ICON Restore $STATUS. Summary sent."
else
    echo "[!] Operation cancelled."
fi

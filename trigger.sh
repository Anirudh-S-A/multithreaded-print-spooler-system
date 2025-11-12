#!/bin/bash

# ================== CONFIGURATION ==================
CC=gcc
CFLAGS="-Wall -Wextra -pthread"

PORT=8080  # Server port

# Paths now prefixed with src/
ADMIN_SRC="src/client/admin/admin_client.c"
USER_SRC="src/client/user/user_client.c"
ADMIN_OUT="src/client/admin/admin_client"
USER_OUT="src/client/user/user_client"

ADMIN_JOBS_DIR="src/client/admin/jobs"
USER_JOBS_DIR="src/client/user/jobs"

MUTEX_SERVER_SRC="src/server/mutex/server.c"
SEMAPHORE_SERVER_SRC="src/server/semaphore/server.c"
MUTEX_SERVER_OUT="src/server/mutex/server_mutex"
SEMAPHORE_SERVER_OUT="src/server/semaphore/server_semaphore"

GREEN="\e[32m"
RED="\e[31m"
YELLOW="\e[33m"
BLUE="\e[34m"
RESET="\e[0m"

# ================== FUNCTIONS ==================
compile_file() {
    local src="$1"
    local out="$2"
    local desc="$3"

    echo -e "${YELLOW}Compiling: ${desc}${RESET}"
    if $CC $CFLAGS "$src" -o "$out" >/dev/null 2>&1; then
        echo -e "${GREEN}✅ Successfully compiled: ${desc}${RESET}"
    else
        echo -e "${RED}❌ Failed to compile: ${desc}${RESET}"
        exit 1
    fi
}

cleanup_port() {
    echo -e "${YELLOW}🔍 Checking if port $PORT is in use...${RESET}"
    local pid=$(sudo lsof -ti tcp:"$PORT")

    if [ -n "$pid" ]; then
        echo -e "${RED}⚠️  Port $PORT is busy. Killing process $pid...${RESET}"
        sudo kill -9 "$pid" >/dev/null 2>&1
        sleep 1
        echo -e "${GREEN}✅ Port $PORT is now free.${RESET}"
    else
        echo -e "${GREEN}✅ Port $PORT is already free.${RESET}"
    fi
}

collect_jobs() {
    local job_dir="$1"
    local label="$2"
    local output_var="$3"

    local files=($(ls "$job_dir"/*.txt 2>/dev/null | sort))
    local collected=()

    for job_file in "${files[@]}"; do
        while IFS= read -r line || [ -n "$line" ]; do
            [[ -z "$line" || "$line" =~ ^# ]] && continue
            collected+=("$label|$line")
        done < "$job_file"
    done

    eval "$output_var=(\"\${collected[@]}\")"
}

run_randomized_jobs() {
    local all_jobs=("$@")

    # Shuffle the combined jobs
    mapfile -t shuffled_jobs < <(printf '%s\n' "${all_jobs[@]}" | shuf)

    echo -e "\n${BLUE}--- Dispatching Mixed Print Jobs ---${RESET}"

    for job in "${shuffled_jobs[@]}"; do
        IFS='|' read -r role file <<< "$job"
        case $role in
            Admin)
                echo -e "${YELLOW}[ADMIN] Printing:${RESET} $file"
                "$ADMIN_OUT" "$file" &
                ;;
            User)
                echo -e "${YELLOW}[USER] Printing:${RESET} $file"
                "$USER_OUT" "$file" &
                ;;
        esac
        # Random delay between 1–3 seconds (fractional for realism)
        sleep $(awk -v min=0.5 -v max=2 'BEGIN{srand(); print min+rand()*(max-min)}')
    done

    wait
    echo -e "${GREEN}🏁 All mixed print jobs completed.${RESET}"
}

# ================== MAIN ==================
echo "================ Multithreaded Print Spooler System ================"

# Check directory structure
for dir in "$ADMIN_JOBS_DIR" "$USER_JOBS_DIR" "src/server/mutex" "src/server/semaphore"; do
    [ ! -d "$dir" ] && { echo -e "${RED}❌ Missing directory: $dir${RESET}"; exit 1; }
done

# Clean up any leftover process using port 8080
cleanup_port

# Compile all source files
compile_file "$MUTEX_SERVER_SRC" "$MUTEX_SERVER_OUT" "server_mutex.c"
compile_file "$SEMAPHORE_SERVER_SRC" "$SEMAPHORE_SERVER_OUT" "server_semaphore.c"
compile_file "$ADMIN_SRC" "$ADMIN_OUT" "admin_client.c"
compile_file "$USER_SRC" "$USER_OUT" "user_client.c"

echo -e "\n${GREEN}✅ Compilation complete.${RESET}"
echo "==============================================================="

# Ask which server to run
read -p "Run which server? (mutex/semaphore): " choice
choice=$(echo "$choice" | tr '[:upper:]' '[:lower:]')

case $choice in
    mutex)
        echo -e "${BLUE}Starting Mutex Server on port $PORT...${RESET}"
        "$MUTEX_SERVER_OUT" &
        ;;
    semaphore)
        echo -e "${BLUE}Starting Semaphore Server on port $PORT...${RESET}"
        "$SEMAPHORE_SERVER_OUT" &
        ;;
    *)
        echo -e "${RED}Invalid choice. Exiting.${RESET}"
        exit 1
        ;;
esac

sleep 2

# Collect all jobs
declare -a admin_jobs user_jobs all_jobs
collect_jobs "$ADMIN_JOBS_DIR" "Admin" admin_jobs
collect_jobs "$USER_JOBS_DIR" "User" user_jobs

# Merge and shuffle for random mix
all_jobs=("${admin_jobs[@]}" "${user_jobs[@]}")

# Run randomized interleaved jobs
run_randomized_jobs "${all_jobs[@]}"

echo "=================================================================="
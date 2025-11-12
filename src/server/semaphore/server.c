#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <pthread.h>
#include <arpa/inet.h>
#include <semaphore.h>

#define PORT 8080
#define MAX_JOBS 100

typedef enum
{
    ADMIN = 0,
    USER = 1
} Role;

typedef struct
{
    char filename[100];
    Role role;
    int job_id;
} PrintJob;

typedef struct
{
    PrintJob jobs[MAX_JOBS];
    int count;
} PrintQueue;

pthread_mutex_t queue_mutex = PTHREAD_MUTEX_INITIALIZER;
sem_t job_semaphore; // semaphore replaces condition variable
PrintQueue queue;
int job_counter = 0;

// Add job based on priority
void add_job(PrintJob job)
{
    int i = queue.count - 1;
    while (i >= 0 && queue.jobs[i].role > job.role)
    {
        queue.jobs[i + 1] = queue.jobs[i];
        i--;
    }
    queue.jobs[i + 1] = job;
    queue.count++;
}

// Display the current queue
void display_queue()
{
    printf("\n\n========== PRINT QUEUE ==========\n");

    if (queue.count == 0)
    {
        printf("[EMPTY]\n");
    }
    else
    {
        // Dynamic width: 2 digits if <100 jobs, else 3
        int width = (queue.count >= 100) ? 3 : 2;

        for (int i = 0; i < queue.count; i++)
        {
            printf("  #%0*d | %-20s | %-5s\n",
                   width,
                   queue.jobs[i].job_id,
                   queue.jobs[i].filename,
                   queue.jobs[i].role == ADMIN ? "ADMIN" : "USER");
        }
    }

    printf("=================================\n\n");
}

PrintJob get_next_job()
{
    PrintJob job = queue.jobs[0];
    for (int i = 1; i < queue.count; i++)
        queue.jobs[i - 1] = queue.jobs[i];
    queue.count--;
    return job;
}

// Spooler thread that continuously prints jobs
void *spooler_thread(void *arg)
{
    while (1)
    {
        sem_wait(&job_semaphore); // wait until at least one job is available

        pthread_mutex_lock(&queue_mutex);
        PrintJob job = get_next_job();
        pthread_mutex_unlock(&queue_mutex);

        printf("\n[SERVER] Printing job #%d (%s) | Role: %s\n",
               job.job_id, job.filename,
               job.role == ADMIN ? "ADMIN" : "USER");

        sleep(2); // simulate print duration

        printf("[SERVER] Finished job #%d (%s)\n", job.job_id, job.filename);
    }
    return NULL;
}

// Handles each client connection
void *client_handler(void *socket_desc)
{
    int client_sock = *(int *)socket_desc;
    free(socket_desc);

    char buffer[128];
    int bytes_read = recv(client_sock, buffer, sizeof(buffer) - 1, 0);
    if (bytes_read <= 0)
    {
        close(client_sock);
        return NULL;
    }

    buffer[bytes_read] = '\0';
    char role_str[10], filename[100];
    sscanf(buffer, "%s %s", role_str, filename);

    Role role = (strcmp(role_str, "admin") == 0) ? ADMIN : USER;

    PrintJob new_job;
    strcpy(new_job.filename, filename);
    new_job.role = role;

    pthread_mutex_lock(&queue_mutex);
    new_job.job_id = ++job_counter;
    add_job(new_job);
    pthread_mutex_unlock(&queue_mutex);

    sem_post(&job_semaphore); // signal that a new job is available

    printf("[SERVER] Job received: #%d (%s) from %s\n",
           new_job.job_id, new_job.filename,
           role == ADMIN ? "ADMIN" : "USER");

    display_queue();

    close(client_sock);
    return NULL;
}

int main()
{
    int server_fd, new_socket;
    struct sockaddr_in address;
    int addrlen = sizeof(address);

    queue.count = 0;
    sem_init(&job_semaphore, 0, 0); // initialize semaphore with count = 0

    pthread_t spooler;
    pthread_create(&spooler, NULL, spooler_thread, NULL);

    if ((server_fd = socket(AF_INET, SOCK_STREAM, 0)) == 0)
    {
        perror("Socket failed");
        exit(EXIT_FAILURE);
    }

    address.sin_family = AF_INET;
    address.sin_addr.s_addr = INADDR_ANY;
    address.sin_port = htons(PORT);

    if (bind(server_fd, (struct sockaddr *)&address, sizeof(address)) < 0)
    {
        perror("Bind failed");
        exit(EXIT_FAILURE);
    }

    if (listen(server_fd, 3) < 0)
    {
        perror("Listen failed");
        exit(EXIT_FAILURE);
    }

    printf("[SERVER] Print Spooler (Semaphore Version) running on port %d...\n", PORT);

    while (1)
    {
        if ((new_socket = accept(server_fd, (struct sockaddr *)&address, (socklen_t *)&addrlen)) < 0)
        {
            perror("Accept failed");
            continue;
        }

        pthread_t client_thread;
        int *new_sock = malloc(sizeof(int));
        *new_sock = new_socket;
        pthread_create(&client_thread, NULL, client_handler, new_sock);
        pthread_detach(client_thread);
    }

    sem_destroy(&job_semaphore);
    close(server_fd);
    return 0;
}

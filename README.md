# Multithreaded Print Spooler System

## 📘 Introduction

The **Multithreaded Print Spooler System** simulates a real-world print management service that handles **multiple user print requests concurrently**. This project demonstrates core **Operating Systems (OS)** and **Concurrency** concepts using **Threads**, **Mutexes**, **Condition Variables**, and **Semaphores** in the **C programming language**.

The system consists of:
- **Server**: Manages the shared print queue, processes print jobs, and handles multiple client connections.
- **Clients (Admin & User)**: Submit print jobs (filenames) to the server.

Admin jobs always have **higher priority** than User jobs. The queue rearranges dynamically when a new job is added, ensuring Admin jobs are always printed first while maintaining FIFO (First In, First Out) order among same-priority jobs.

The implementation showcases:
- **Thread synchronization** using `pthread_mutex_t`.
- **Thread signaling** using `pthread_cond_t` or `sem_t`.
- **Randomized client job submissions** using timers.
- **Queue visualization** to track print order and priority changes.

---

## 🧩 System Architecture Overview

### 1. **Server Components**

The server is responsible for:
- Accepting client connections.
- Creating a handler thread for each client.
- Maintaining and managing a shared priority queue.
- Using a **spooler thread** to continuously print jobs in priority order.

### 2. **Client Components**

There are two types of clients:
- **Admin Client**: Automatically marks job role as `ADMIN`.
- **User Client**: Automatically marks job role as `USER`.

Both send job filenames to the server at **random intervals** to simulate real-world print traffic.

### 3. **Synchronization Mechanisms**

Two versions exist for the server:

| Type | Mechanism Used | Purpose |
|------|----------------|----------|
| **Mutex-based Server** | `pthread_mutex_t` + `pthread_cond_t` | Synchronizes access and signals the printer thread |
| **Semaphore-based Server** | `pthread_mutex_t` + `sem_t` | Uses a semaphore to track available jobs |

---

## ⚙️ Project Folder Structure

```
clients/
 ├── admin/
 │   ├── jobs/                # Admin job files
 │   ├── admin_client.c       # Admin client code
 ├── user/
 │   ├── jobs/                # User job files
 │   ├── user_client.c        # User client code
server/
 ├── mutex/
 │   ├── server_mutex.c       # Mutex + condition variable server
 ├── semaphore/
 │   ├── server_semaphore.c   # Semaphore-based server
trigger.sh                    # Shell script to trigger jobs automatically
job_file_example.txt           # Sample job file input
```

---

## 🔍 Conceptual Explanation

### 🧵 Threads
Threads allow the server to handle multiple clients concurrently.
- One **spooler thread** continuously monitors the print queue.
- Each **client connection** spawns a separate handler thread.

**Why threads?**
> Threads share memory space, so they can efficiently access and update a common print queue without using heavy inter-process communication.

---

### 🔒 Mutex (Mutual Exclusion)

A **mutex** ensures that only one thread at a time accesses shared data (like the queue or job counter).

```c
pthread_mutex_lock(&queue_mutex);
add_job(new_job);
pthread_mutex_unlock(&queue_mutex);
```

**Where it’s used:**
1. When adding a job (`client_handler` thread).
2. When removing a job (`spooler_thread`).

**Why needed?**
> Prevents race conditions, where multiple threads try to modify the queue simultaneously.

---

### ⚙️ Condition Variables (Mutex Version)

Condition variables (`pthread_cond_t`) are used with mutexes to **signal** the spooler when a new job is added.

```c
while (queue.count == 0)
    pthread_cond_wait(&queue_cond, &queue_mutex);

pthread_cond_signal(&queue_cond);
```

**Purpose:**
- Prevents busy-waiting (CPU wastage).
- Makes the spooler sleep until a new job arrives.

---

### 🧮 Semaphores (Semaphore Version)

The semaphore-based version replaces condition variables with a **counting semaphore**:

```c
sem_wait(&job_semaphore); // Wait until a job is available
sem_post(&job_semaphore); // Signal a new job
```

**Advantages:**
- Simpler representation of “job availability.”
- Easier to scale to multiple printers (threads).

**Analogy:**
> The semaphore’s value represents the number of print jobs currently waiting.

---

### 🗂️ Priority Queue Management

Each time a new job arrives, it’s added into the queue in sorted order:
```c
while (i >= 0 && queue.jobs[i].role > job.role)
    queue.jobs[i + 1] = queue.jobs[i];
```
- **Admin = 0**, **User = 1** → Admins always come first.
- The rest maintain FIFO ordering.

No separate rearrangement is needed — the queue automatically maintains correct order on every insertion.

---

### 🖨️ Queue Visualization

After every new job addition, the queue is displayed:
```c
========== PRINT QUEUE ==========
  #2 | admin_report.pdf | ADMIN
  #1 | notes.txt         | USER
=================================
```
This helps debug and visualize job flow and priority changes.

---

### ⏱️ Randomized Job Submissions (Clients)

Clients send new print jobs at random intervals to simulate real-world behavior:
```c
int delay = rand() % 5 + 2;
sleep(delay);
```
Each client reads filenames from job files or user input and keeps sending requests to the server.

---

## 💡 Example Flow

1. Server starts and waits for clients.
2. Admin and User clients connect independently.
3. User submits `user_job_sequence_1.txt`.
4. Admin later submits `admin_job_sequence_2.txt`.
5. Server rearranges queue — Admin job goes first.
6. Spooler prints jobs sequentially.

**Server Output:**
```
[SERVER] Job received: #1 (user_job_sequence_1.txt) from USER
[SERVER] Job received: #2 (admin_job_sequence_2.txt) from ADMIN

========== PRINT QUEUE ==========
  #2 | admin_job_sequence_2.txt | ADMIN
  #1 | user_job_sequence_1.txt  | USER
=================================
```

---

## 🧠 Common Viva / Exam Questions

### 🔹 Threads and Concurrency
**Q:** Why do we use threads instead of processes?
> Threads share the same memory space, reducing overhead and improving efficiency in shared data communication.

**Q:** What is a race condition?
> When two or more threads try to modify shared data simultaneously, leading to inconsistent results.

**Q:** How does a mutex prevent race conditions?
> By allowing only one thread to access a critical section at a time.

---

### 🔹 Synchronization
**Q:** Difference between a mutex and a semaphore?
> A mutex is a binary lock (owned by a thread), while a semaphore is a counting mechanism that tracks resource availability and can be signaled by any thread.

**Q:** Why do we need condition variables or semaphores when we already have mutexes?
> Mutexes only control access; condition variables/semaphores provide *coordination* between threads.

---

### 🔹 Priority Queue
**Q:** How are jobs prioritized?
> Admin jobs have priority value `0`, User jobs have priority `1`. The queue sorts accordingly at insertion.

**Q:** When is the queue rearranged?
> Automatically during each new job insertion, not after printing.

---

### 🔹 OS Concepts
**Q:** What’s the difference between concurrency and parallelism?
> Concurrency means handling multiple tasks at once (interleaved), while parallelism executes them simultaneously (multi-core).

**Q:** Why is `sleep()` used in the spooler?
> To simulate real printing time and visualize sequential processing.

---

### 🔹 Networking
**Q:** Why use sockets here?
> Sockets allow inter-process communication between clients and the server, simulating remote job submissions.

**Q:** What kind of socket communication is used?
> TCP (`SOCK_STREAM`), which ensures reliable, ordered data delivery.

---

### 🔹 Real-World Analogy
**Q:** How is this similar to a real print server?
> - Clients = users sending print requests.
> - Server = print spooler managing job order.
> - Spooler thread = printer hardware processing one job at a time.
> - Mutex/Semaphore = synchronization for safe queue access.

---

## 🧾 Conclusion

The Multithreaded Print Spooler System effectively demonstrates synchronization, communication, and concurrent job scheduling in a networked environment. It’s a compact, practical model of real OS-level printer queue management — combining **threads**, **mutexes**, **semaphores**, and **sockets** to achieve safe, prioritized multitasking.

Key takeaways:
- Mutex ensures data consistency.
- Condition variable/semaphore ensures efficient coordination.
- Threaded design ensures concurrency.
- Priority queue ensures fairness and control.

---

## 📚 Study Summary
| Concept | Implemented In | Purpose |
|----------|----------------|----------|
| Threads | `pthread_create()` | Handle concurrent clients and print jobs |
| Mutex | `pthread_mutex_lock()` / `unlock()` | Protect shared queue |
| Condition Variable | `pthread_cond_wait()` / `signal()` | Notify spooler of new jobs |
| Semaphore | `sem_wait()` / `sem_post()` | Count available jobs |
| TCP Sockets | `socket()`, `bind()`, `listen()`, `accept()` | Communication between clients and server |
| Priority Queue | Custom insertion sort | Maintain Admin > User job order |

---

## How to Run

### 🔹In you root directory, where trigger.sh is present, run:

```c
chmod u+x trigger.sh
```

This command elevates the permission of trigger.sh so that it can be be executed.

### 🔹 Then run:

```c
./trigger.sh
```
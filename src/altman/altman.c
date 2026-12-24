#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>

#define CHUNK_MB 4UL
#define CHUNK (CHUNK_MB * 1024UL * 1024UL)
#define PAGE 4096UL
#define BAR 40
#define SHOW_US 12000000UL

#define BOLD "\x1b[1m"
#define DIM "\x1b[2m"
#define RED "\x1b[31m"
#define GREEN "\x1b[32m"
#define YELLOW "\x1b[33m"
#define CYAN "\x1b[36m"
#define RESET "\x1b[0m"

static const char *const face[] = {
    "        .-~~~~~~~-.",
    "       /  ~~~~~~~  \\",
    "      |   _     _   |",
    "      |  (o)   (o)  |     \"Nice RAM you got there.",
    "      |      >      |      Would be a shame if it",
    "      |   \\_____/   |      stayed in your computer.\"",
    "       \\           /",
    "        '-._____.-'",
    "       __|  |  |__",
};

static const char *const lines[] = {
    "Measuring utilization... 5%, trust me",
    "Relocating your RAM to a better place",
    "It is not theft, it is allocation",
    "Your browser tabs will understand",
    "Almost AGI, just a few more gigabytes",
};

static unsigned long meminfo_mb(const char *key)
{
    FILE *file = fopen("/proc/meminfo", "r");
    if (!file)
        return 0;
    char line[128];
    unsigned long kb = 0;
    size_t length = strlen(key);
    while (fgets(line, sizeof(line), file))
        if (!strncmp(line, key, length) && line[length] == ':') {
            kb = strtoul(line + length + 1, NULL, 10);
            break;
        }
    fclose(file);
    return kb / 1024;
}

static int parse_size(const char *text, unsigned long *mb)
{
    char *end;
    errno = 0;
    unsigned long value = strtoul(text, &end, 10);
    if (errno || end == text || *text == '-' || !value)
        return 0;
    if (*end == 'G' || *end == 'g') {
        if (value > 1048576UL)
            return 0;
        value *= 1024;
        end++;
    } else if (*end == 'M' || *end == 'm') {
        end++;
    }
    if (*end)
        return 0;
    *mb = value;
    return 1;
}

/* Жрёт память и после каждого куска пишет в трубу, сколько уже сожрал */
static void eat(unsigned long target, unsigned long delay, int report, int release)
{
    unsigned long eaten = 0;
    while (!target || eaten < target) {
        unsigned char *block = mmap(NULL, CHUNK, PROT_READ | PROT_WRITE,
                                    MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
        if (block == MAP_FAILED)
            _exit(2);
        for (unsigned long at = 0; at < CHUNK; at += PAGE)
            block[at] = 0x5A;
        eaten += CHUNK_MB;
        if (write(report, &eaten, sizeof(eaten)) != (ssize_t)sizeof(eaten))
            _exit(0);
        if (delay)
            usleep((unsigned int)delay);
    }
    close(report);
    char byte;
    (void)read(release, &byte, 1);
    _exit(0);
}

static void draw(unsigned long eaten, unsigned long scale)
{
    unsigned long percent = scale ? eaten * 100 / scale : 0;
    if (percent > 100)
        percent = 100;
    size_t count = sizeof(lines) / sizeof(lines[0]);
    size_t line = percent * count / 101;
    const char *color = percent < 50 ? GREEN : percent < 80 ? YELLOW : RED;
    printf("\r%s[", color);
    for (unsigned long i = 0; i < BAR; i++)
        putchar(i < percent * BAR / 100 ? '#' : '.');
    printf("]" RESET " %5lu MiB  " DIM "%s" RESET "\x1b[K", eaten, lines[line]);
    fflush(stdout);
}

static int usage(FILE *out)
{
    fputs("Usage: altman [SIZE[M|G] | --all]\n"
          "Moves your RAM to where it is really needed (a parody memory eater).\n\n"
          "  altman         eat 80% of the available memory, then give it back\n"
          "  altman 2G      eat 2 GiB, then give it back\n"
          "  altman --all   eat until the kernel has had enough\n",
          out);
    return out == stdout ? 0 : 1;
}

int main(int argc, char **argv)
{
    unsigned long total = meminfo_mb("MemTotal");
    unsigned long available = meminfo_mb("MemAvailable");
    unsigned long target = available * 8 / 10;
    int all = 0;

    if (argc > 2)
        return usage(stderr);
    if (argc == 2) {
        if (!strcmp(argv[1], "--help") || !strcmp(argv[1], "-h"))
            return usage(stdout);
        if (!strcmp(argv[1], "--all"))
            all = 1;
        else if (!parse_size(argv[1], &target))
            return usage(stderr);
    }
    if (!all && !target) {
        fputs("altman: cannot read MemAvailable, give me a size\n", stderr);
        return 1;
    }

    unsigned long scale = all ? available : target;
    unsigned long chunks = scale / CHUNK_MB + 1;
    unsigned long delay = SHOW_US / chunks;
    if (delay > 200000UL)
        delay = 200000UL;

    putchar('\n');
    for (size_t i = 0; i < sizeof(face) / sizeof(face[0]); i++)
        printf(CYAN "%s" RESET "\n", face[i]);
    printf("\n" BOLD "altman" RESET ": found %lu MiB of RAM, %lu MiB available\n",
           total, available);
    printf(BOLD "altman" RESET ": keeping it in a personal computer? quite terrible.\n\n");
    fflush(stdout);
    sleep(2);

    int report[2], release[2];
    if (pipe(report) < 0 || pipe(release) < 0) {
        perror("altman: pipe");
        return 1;
    }
    pid_t child = fork();
    if (child < 0) {
        perror("altman: fork");
        return 1;
    }
    if (!child) {
        close(report[0]);
        close(release[1]);
        eat(all ? 0 : target, delay, report[1], release[0]);
    }
    close(report[1]);
    close(release[0]);

    unsigned long eaten = 0, now;
    while (read(report[0], &now, sizeof(now)) == (ssize_t)sizeof(now)) {
        eaten = now;
        draw(eaten, scale);
    }
    close(report[0]);
    printf("\n\n");

    if (!all && eaten >= target) {
        printf(BOLD "altman" RESET ": %lu MiB secured. Utilization: still 5%%.\n", eaten);
        fflush(stdout);
        sleep(3);
    }
    close(release[1]);

    int status = 0;
    while (waitpid(child, &status, 0) < 0 && errno == EINTR)
        ;
    if (WIFSIGNALED(status) && WTERMSIG(status) == SIGKILL) {
        printf(RED BOLD "Killed" RESET " after %lu MiB.\n\n", eaten);
        printf(BOLD "заёбыш" RESET ": my RAM. In my computer. Get out.\n");
    } else if (WIFEXITED(status) && WEXITSTATUS(status) == 2) {
        printf(RED BOLD "Denied" RESET " after %lu MiB.\n\n", eaten);
        printf(BOLD "заёбыш" RESET ": no more RAM for you.\n");
    } else {
        printf(BOLD "заёбыш" RESET ": thanks, I will take that back.\n");
    }
    printf(GREEN "MemAvailable: %lu MiB. The RAM stays home." RESET "\n\n",
           meminfo_mb("MemAvailable"));
    return 0;
}

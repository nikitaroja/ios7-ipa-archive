#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/time.h>
#include <sys/wait.h>
#include <unistd.h>

#define IPA_INSTALLER_PORT 48271
#define MAX_IPA_SIZE (1024LL * 1024LL * 1024LL)
#define IPA_DIRECTORY "/var/mobile/Media/IPAArchive"
#define IPA_TOKEN_PATH "/Applications/IPAArchive.app/bridge.token"

static int write_all(int fd, const char *data, size_t length) {
    size_t offset = 0;
    while (offset < length) {
        ssize_t written = write(fd, data + offset, length - offset);
        if (written < 0 && errno == EINTR) {
            continue;
        }
        if (written <= 0) {
            return -1;
        }
        offset += (size_t)written;
    }
    return 0;
}

static int token_is_valid(const char *provided) {
    static const char hex[] = "0123456789abcdef";
    unsigned char token[32];
    char expected[65];
    int fd = open(IPA_TOKEN_PATH, O_RDONLY);
    size_t offset = 0;
    size_t i;
    unsigned int difference = 0;

    if (fd < 0) {
        return 0;
    }
    while (offset < sizeof(token)) {
        ssize_t count = read(fd, token + offset, sizeof(token) - offset);
        if (count < 0 && errno == EINTR) {
            continue;
        }
        if (count <= 0) {
            close(fd);
            return 0;
        }
        offset += (size_t)count;
    }
    close(fd);

    for (i = 0; i < sizeof(token); i++) {
        expected[i * 2] = hex[token[i] >> 4];
        expected[i * 2 + 1] = hex[token[i] & 15];
    }
    expected[64] = '\0';
    if (strlen(provided) != 64) {
        return 0;
    }
    for (i = 0; i < 64; i++) {
        difference |= (unsigned int)(expected[i] ^ provided[i]);
    }
    return difference == 0;
}

static int install_request(int client) {
    char header[96];
    size_t used = 0;
    char byte;
    ssize_t received;
    char path[] = IPA_DIRECTORY "/install-XXXXXX.ipa";
    int file;
    long long total = 0;
    char buffer[32768];
    pid_t child;
    int status;
    int exec_pipe[2];
    int output_pipe[2];
    int exec_error = 0;
    ssize_t exec_error_bytes;
    ssize_t output_bytes;
    size_t exec_error_offset = 0;
    size_t output_length = 0;
    int output_truncated = 0;
    char output[3072];
    int installer_exit_code;

    while (used < sizeof(header) - 1) {
        received = read(client, &byte, 1);
        if (received <= 0) {
            return -1;
        }
        if (byte == '\n') {
            break;
        }
        header[used++] = byte;
    }
    header[used] = '\0';
    if (strncmp(header, "IPAARCHIVE/1 ", 13) != 0 ||
        !token_is_valid(header + 13)) {
        write_all(client, "ERR protocol\n", 13);
        return -1;
    }

    mkdir(IPA_DIRECTORY, 0755);
    file = mkstemps(path, 4);
    if (file < 0) {
        write_all(client, "ERR storage\n", 12);
        return -1;
    }

    while ((received = read(client, buffer, sizeof(buffer))) > 0) {
        total += received;
        if (total > MAX_IPA_SIZE || write_all(file, buffer, (size_t)received) != 0) {
            close(file);
            unlink(path);
            write_all(client, "ERR transfer\n", 13);
            return -1;
        }
    }
    close(file);
    if (received < 0 || total == 0) {
        unlink(path);
        write_all(client, "ERR transfer\n", 13);
        return -1;
    }

    if (pipe(exec_pipe) != 0) {
        unlink(path);
        write_all(client, "ERR installer\n", 14);
        return -1;
    }
    if (fcntl(exec_pipe[1], F_SETFD, FD_CLOEXEC) != 0) {
        close(exec_pipe[0]);
        close(exec_pipe[1]);
        unlink(path);
        write_all(client, "ERR installer\n", 14);
        return -1;
    }
    if (pipe(output_pipe) != 0) {
        close(exec_pipe[0]);
        close(exec_pipe[1]);
        unlink(path);
        write_all(client, "ERR installer\n", 14);
        return -1;
    }

    child = fork();
    if (child == 0) {
        close(exec_pipe[0]);
        close(output_pipe[0]);
        if (dup2(output_pipe[1], STDOUT_FILENO) < 0 ||
            dup2(output_pipe[1], STDERR_FILENO) < 0) {
            exec_error = errno;
            write_all(exec_pipe[1], (const char *)&exec_error, sizeof(exec_error));
            close(exec_pipe[1]);
            close(output_pipe[1]);
            _exit(127);
        }
        close(output_pipe[1]);
        execl("/usr/bin/ipainstaller", "ipainstaller", path, (char *)NULL);
        exec_error = errno;
        write_all(exec_pipe[1], (const char *)&exec_error, sizeof(exec_error));
        close(exec_pipe[1]);
        _exit(127);
    }
    if (child < 0) {
        close(exec_pipe[0]);
        close(exec_pipe[1]);
        close(output_pipe[0]);
        close(output_pipe[1]);
        unlink(path);
        write_all(client, "ERR installer\n", 14);
        return -1;
    }
    close(exec_pipe[1]);
    close(output_pipe[1]);
    do {
        exec_error_bytes = read(exec_pipe[0],
                                (char *)&exec_error + exec_error_offset,
                                sizeof(exec_error) - exec_error_offset);
        if (exec_error_bytes > 0) {
            exec_error_offset += (size_t)exec_error_bytes;
        }
    } while ((exec_error_bytes > 0 || (exec_error_bytes < 0 && errno == EINTR)) &&
             exec_error_offset < sizeof(exec_error));
    close(exec_pipe[0]);
    while ((output_bytes = read(output_pipe[0], buffer, sizeof(buffer))) > 0 ||
           (output_bytes < 0 && errno == EINTR)) {
        if (output_bytes < 0) {
            continue;
        }
        size_t available = sizeof(output) - 1 - output_length;
        size_t copy_length = (size_t)output_bytes < available
            ? (size_t)output_bytes
            : available;
        if (copy_length > 0) {
            memcpy(output + output_length, buffer, copy_length);
            output_length += copy_length;
        }
        if (copy_length < (size_t)output_bytes) {
            output_truncated = 1;
        }
    }
    close(output_pipe[0]);
    while (output_length > 0 &&
           (output[output_length - 1] == '\n' || output[output_length - 1] == '\r')) {
        output_length--;
    }
    if (output_truncated) {
        static const char truncated[] = "\n[installer output truncated]";
        size_t marker_length = sizeof(truncated) - 1;
        if (marker_length < sizeof(output) - 1) {
            if (output_length > sizeof(output) - 1 - marker_length) {
                output_length = sizeof(output) - 1 - marker_length;
            }
            memcpy(output + output_length, truncated, marker_length);
            output_length += marker_length;
        }
    }
    output[output_length] = '\0';
    received = waitpid(child, &status, 0);
    while (received < 0 && errno == EINTR) {
        received = waitpid(child, &status, 0);
    }
    unlink(path);
    if (exec_error_offset == sizeof(exec_error)) {
        char response[64];
        int response_length = snprintf(response, sizeof(response),
                                       "ERR installer-exec %d\n", exec_error);
        if (response_length > 0) {
            write_all(client, response, (size_t)response_length);
        }
        if (output_length > 0) {
            write_all(client, output, output_length);
            write_all(client, "\n", 1);
        }
        return -1;
    }
    if (received >= 0 && WIFEXITED(status) && WEXITSTATUS(status) == 0) {
        return write_all(client, "OK installed\n", 13);
    }
    if (received >= 0 && WIFEXITED(status)) {
        installer_exit_code = WEXITSTATUS(status);
        char response[64];
        int response_length = snprintf(response, sizeof(response),
                                       "ERR installer-exit %d\n", installer_exit_code);
        if (response_length > 0) {
            write_all(client, response, (size_t)response_length);
        }
        if (output_length > 0) {
            write_all(client, output, output_length);
            write_all(client, "\n", 1);
        }
    } else if (received >= 0 && WIFSIGNALED(status)) {
        char response[64];
        int response_length = snprintf(response, sizeof(response),
                                       "ERR installer-signal %d\n", WTERMSIG(status));
        if (response_length > 0) {
            write_all(client, response, (size_t)response_length);
        }
        if (output_length > 0) {
            write_all(client, output, output_length);
            write_all(client, "\n", 1);
        }
    } else {
        write_all(client, "ERR installer-status\n", 21);
    }
    return -1;
}

int main(void) {
    int server;
    int client;
    int reuse = 1;
    struct sockaddr_in address;

    signal(SIGPIPE, SIG_IGN);
    server = socket(AF_INET, SOCK_STREAM, 0);
    if (server < 0) {
        return 1;
    }
    setsockopt(server, SOL_SOCKET, SO_REUSEADDR, &reuse, sizeof(reuse));
    memset(&address, 0, sizeof(address));
    address.sin_len = sizeof(address);
    address.sin_family = AF_INET;
    address.sin_port = htons(IPA_INSTALLER_PORT);
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (bind(server, (struct sockaddr *)&address, sizeof(address)) != 0 || listen(server, 4) != 0) {
        close(server);
        return 2;
    }

    for (;;) {
        client = accept(server, NULL, NULL);
        if (client < 0) {
            if (errno == EINTR) {
                continue;
            }
            sleep(1);
            continue;
        }
        struct timeval timeout;
        timeout.tv_sec = 30;
        timeout.tv_usec = 0;
        setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof(timeout));
        setsockopt(client, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof(timeout));
        install_request(client);
        close(client);
    }
}

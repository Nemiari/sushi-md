/* SPDX-License-Identifier: GPL-2.0-or-later
 * Markdown-to-HTML converter for GNOME Sushi using libmd4c-html.
 */

#define _POSIX_C_SOURCE 200809L

#include <errno.h>
#include <fcntl.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#include <md4c-html.h>

/* 64 MiB upper bound; safely fits inside MD_SIZE (unsigned 32-bit). */
#define MAX_INPUT_BYTES (64u * 1024u * 1024u)
#define INITIAL_BUF_CAP (16u * 1024u)
#define STDOUT_BUF_SIZE (64u * 1024u)

struct output_state {
    bool write_error;
};

static void
write_output(const MD_CHAR *text, MD_SIZE size, void *userdata)
{
    struct output_state *state = userdata;
    if (state->write_error || size == 0)
        return;

    if (fwrite(text, 1, (size_t)size, stdout) != (size_t)size)
        state->write_error = true;
}

static int
read_all_fd(int fd, char **out_buf, size_t *out_len)
{
    size_t cap = INITIAL_BUF_CAP;
    size_t len = 0;
    char *buf = malloc(cap);
    if (!buf) {
        fprintf(stderr, "sushi-md-html: out of memory\n");
        return -1;
    }

    for (;;) {
        if (len == cap) {
            if (cap >= MAX_INPUT_BYTES) {
                fprintf(stderr, "sushi-md-html: input exceeds %u bytes\n", MAX_INPUT_BYTES);
                free(buf);
                return -1;
            }
            size_t next_cap = cap * 2;
            if (next_cap > MAX_INPUT_BYTES)
                next_cap = MAX_INPUT_BYTES;
            char *grown = realloc(buf, next_cap);
            if (!grown) {
                fprintf(stderr, "sushi-md-html: out of memory\n");
                free(buf);
                return -1;
            }
            buf = grown;
            cap = next_cap;
        }

        ssize_t n = read(fd, buf + len, cap - len);
        if (n < 0) {
            if (errno == EINTR)
                continue;
            fprintf(stderr, "sushi-md-html: read failed: %s\n", strerror(errno));
            free(buf);
            return -1;
        }
        if (n == 0)
            break;
        len += (size_t)n;
    }

    *out_buf = buf;
    *out_len = len;
    return 0;
}

static int
render_buffer(const char *data, size_t len)
{
    if (len == 0)
        return 0;

    if (len > MAX_INPUT_BYTES) {
        fprintf(stderr, "sushi-md-html: input exceeds %u bytes\n", MAX_INPUT_BYTES);
        return -1;
    }

    static char outbuf[STDOUT_BUF_SIZE];
    setvbuf(stdout, outbuf, _IOFBF, sizeof(outbuf));

    const unsigned parser_flags = MD_DIALECT_GITHUB | MD_FLAG_PERMISSIVEATXHEADERS;
    const unsigned renderer_flags = MD_HTML_FLAG_SKIP_UTF8_BOM;

    struct output_state state = { .write_error = false };
    int rc = md_html(data, (MD_SIZE)len, write_output, &state, parser_flags, renderer_flags);
    if (rc != 0) {
        fprintf(stderr, "sushi-md-html: md_html failed\n");
        return -1;
    }

    if (fflush(stdout) != 0 || ferror(stdout) || state.write_error) {
        fprintf(stderr, "sushi-md-html: write failed: %s\n", strerror(errno));
        return -1;
    }

    return 0;
}

int
main(int argc, char **argv)
{
    if (argc > 2) {
        fprintf(stderr, "usage: sushi-md-html [FILE|-]\n");
        return 2;
    }

    bool use_stdin = (argc == 1) || (strcmp(argv[1], "-") == 0);
    int fd = STDIN_FILENO;

    if (!use_stdin) {
        fd = open(argv[1], O_RDONLY);
        if (fd < 0) {
            fprintf(stderr, "sushi-md-html: cannot open '%s': %s\n", argv[1], strerror(errno));
            return 1;
        }
    }

    struct stat st;
    if (fstat(fd, &st) == 0 && S_ISREG(st.st_mode)) {
        if (st.st_size < 0) {
            fprintf(stderr, "sushi-md-html: invalid file size\n");
            if (!use_stdin)
                close(fd);
            return 1;
        }
        if (st.st_size == 0) {
            if (!use_stdin)
                close(fd);
            return 0;
        }
        if ((uint64_t)st.st_size > MAX_INPUT_BYTES) {
            fprintf(stderr, "sushi-md-html: input exceeds %u bytes\n", MAX_INPUT_BYTES);
            if (!use_stdin)
                close(fd);
            return 1;
        }

        size_t len = (size_t)st.st_size;
        void *mapped = mmap(NULL, len, PROT_READ, MAP_PRIVATE, fd, 0);
        if (mapped != MAP_FAILED) {
            int rc = render_buffer((const char *)mapped, len);
            munmap(mapped, len);
            if (!use_stdin)
                close(fd);
            return rc == 0 ? 0 : 1;
        }
        /* Fall through to streaming read if mmap fails on this filesystem. */
    }

    char *buf = NULL;
    size_t len = 0;
    int read_rc = read_all_fd(fd, &buf, &len);
    if (!use_stdin)
        close(fd);
    if (read_rc != 0)
        return 1;

    int rc = render_buffer(buf, len);
    free(buf);
    return rc == 0 ? 0 : 1;
}

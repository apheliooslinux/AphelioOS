#define _GNU_SOURCE
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>
#include <wayland-client.h>

#include "ext-foreign-toplevel-list-v1-client-protocol.h"
#include "ext-image-capture-source-v1-client-protocol.h"
#include "ext-image-copy-capture-v1-client-protocol.h"

typedef struct {
    struct ext_foreign_toplevel_handle_v1 *handle;
    char app_id[128];
    char title[256];
    char identifier[128];
    uint32_t width;
    uint32_t height;
    uint32_t shm_fmt;
    int has_fmt;
    int session_done;
    int frame_done;
    int frame_ok;
} WinItem;

static struct wl_display *g_disp = NULL;
static struct wl_shm *g_shm = NULL;
static struct ext_foreign_toplevel_list_v1 *g_tl_list = NULL;
static struct ext_foreign_toplevel_image_capture_source_manager_v1 *g_src_mgr = NULL;
static struct ext_image_copy_capture_manager_v1 *g_cap_mgr = NULL;

static WinItem g_wins[32];
static int g_win_count = 0;

static void sanitize(const char *in, char *out, size_t max_len) {
    size_t j = 0;
    for (size_t i = 0; in && in[i] && j + 1 < max_len; i++) {
        char c = in[i];
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
            (c >= '0' && c <= '9') || c == '-' || c == '_') {
            out[j++] = c;
        } else {
            out[j++] = '_';
        }
    }
    if (j == 0) out[j++] = 'w';
    out[j] = '\0';
}

static void tl_closed(void *data, struct ext_foreign_toplevel_handle_v1 *h) { (void)data; (void)h; }
static void tl_done(void *data, struct ext_foreign_toplevel_handle_v1 *h) { (void)data; (void)h; }
static void tl_title(void *data, struct ext_foreign_toplevel_handle_v1 *h, const char *t) {
    (void)h;
    WinItem *w = (WinItem *)data;
    if (t) snprintf(w->title, sizeof(w->title), "%s", t);
}
static void tl_app_id(void *data, struct ext_foreign_toplevel_handle_v1 *h, const char *a) {
    (void)h;
    WinItem *w = (WinItem *)data;
    if (a) snprintf(w->app_id, sizeof(w->app_id), "%s", a);
}
static void tl_ident(void *data, struct ext_foreign_toplevel_handle_v1 *h, const char *id) {
    (void)h;
    WinItem *w = (WinItem *)data;
    if (id) snprintf(w->identifier, sizeof(w->identifier), "%s", id);
}

static const struct ext_foreign_toplevel_handle_v1_listener tl_handle_listener = {
    .closed = tl_closed,
    .done = tl_done,
    .title = tl_title,
    .app_id = tl_app_id,
    .identifier = tl_ident,
};

static void list_toplevel(void *data, struct ext_foreign_toplevel_list_v1 *list,
                          struct ext_foreign_toplevel_handle_v1 *handle) {
    (void)data; (void)list;
    if (g_win_count >= 32) return;
    WinItem *w = &g_wins[g_win_count++];
    memset(w, 0, sizeof(*w));
    w->handle = handle;
    ext_foreign_toplevel_handle_v1_add_listener(handle, &tl_handle_listener, w);
}
static void list_finished(void *data, struct ext_foreign_toplevel_list_v1 *list) {
    (void)data; (void)list;
}
static const struct ext_foreign_toplevel_list_v1_listener tl_list_listener = {
    .toplevel = list_toplevel,
    .finished = list_finished,
};

static void reg_global(void *data, struct wl_registry *reg, uint32_t name,
                       const char *iface, uint32_t ver) {
    (void)data; (void)ver;
    if (strcmp(iface, wl_shm_interface.name) == 0) {
        g_shm = wl_registry_bind(reg, name, &wl_shm_interface, 1);
    } else if (strcmp(iface, ext_foreign_toplevel_list_v1_interface.name) == 0) {
        g_tl_list = wl_registry_bind(reg, name, &ext_foreign_toplevel_list_v1_interface, 1);
        ext_foreign_toplevel_list_v1_add_listener(g_tl_list, &tl_list_listener, NULL);
    } else if (strcmp(iface, ext_foreign_toplevel_image_capture_source_manager_v1_interface.name) == 0) {
        g_src_mgr = wl_registry_bind(reg, name, &ext_foreign_toplevel_image_capture_source_manager_v1_interface, 1);
    } else if (strcmp(iface, ext_image_copy_capture_manager_v1_interface.name) == 0) {
        g_cap_mgr = wl_registry_bind(reg, name, &ext_image_copy_capture_manager_v1_interface, 1);
    }
}
static void reg_remove(void *data, struct wl_registry *reg, uint32_t name) { (void)data; (void)reg; (void)name; }
static const struct wl_registry_listener reg_listener = { .global = reg_global, .global_remove = reg_remove };

static void sess_size(void *data, struct ext_image_copy_capture_session_v1 *s, uint32_t w, uint32_t h) {
    (void)s;
    WinItem *wi = (WinItem *)data;
    wi->width = w;
    wi->height = h;
}
static void sess_shm(void *data, struct ext_image_copy_capture_session_v1 *s, uint32_t fmt) {
    (void)s;
    WinItem *wi = (WinItem *)data;
    if (!wi->has_fmt || fmt == WL_SHM_FORMAT_ARGB8888 || fmt == WL_SHM_FORMAT_XRGB8888) {
        wi->shm_fmt = fmt;
        wi->has_fmt = 1;
    }
}
static void sess_dmabuf_dev(void *data, struct ext_image_copy_capture_session_v1 *s, struct wl_array *d) { (void)data; (void)s; (void)d; }
static void sess_dmabuf_fmt(void *data, struct ext_image_copy_capture_session_v1 *s, uint32_t f, struct wl_array *m) { (void)data; (void)s; (void)f; (void)m; }
static void sess_done(void *data, struct ext_image_copy_capture_session_v1 *s) {
    (void)s;
    ((WinItem *)data)->session_done = 1;
}
static void sess_stopped(void *data, struct ext_image_copy_capture_session_v1 *s) {
    (void)s;
    ((WinItem *)data)->session_done = -1;
}
static const struct ext_image_copy_capture_session_v1_listener sess_listener = {
    .buffer_size = sess_size,
    .shm_format = sess_shm,
    .dmabuf_device = sess_dmabuf_dev,
    .dmabuf_format = sess_dmabuf_fmt,
    .done = sess_done,
    .stopped = sess_stopped,
};

static void frm_transform(void *d, struct ext_image_copy_capture_frame_v1 *f, uint32_t t) { (void)d; (void)f; (void)t; }
static void frm_damage(void *d, struct ext_image_copy_capture_frame_v1 *f, int32_t x, int32_t y, int32_t w, int32_t h) { (void)d; (void)f; (void)x; (void)y; (void)w; (void)h; }
static void frm_ptime(void *d, struct ext_image_copy_capture_frame_v1 *f, uint32_t hi, uint32_t lo, uint32_t ns) { (void)d; (void)f; (void)hi; (void)lo; (void)ns; }
static void frm_ready(void *data, struct ext_image_copy_capture_frame_v1 *f) {
    (void)f;
    WinItem *wi = (WinItem *)data;
    wi->frame_ok = 1;
    wi->frame_done = 1;
}
static void frm_failed(void *data, struct ext_image_copy_capture_frame_v1 *f, uint32_t reason) {
    (void)f; (void)reason;
    WinItem *wi = (WinItem *)data;
    wi->frame_ok = 0;
    wi->frame_done = 1;
}
static const struct ext_image_copy_capture_frame_v1_listener frm_listener = {
    .transform = frm_transform,
    .damage = frm_damage,
    .presentation_time = frm_ptime,
    .ready = frm_ready,
    .failed = frm_failed,
};

static int capture_window(WinItem *wi) {
    if (!g_src_mgr || !g_cap_mgr || !g_shm || !wi->handle) return 0;
    struct ext_image_capture_source_v1 *src =
        ext_foreign_toplevel_image_capture_source_manager_v1_create_source(g_src_mgr, wi->handle);
    struct ext_image_copy_capture_session_v1 *sess =
        ext_image_copy_capture_manager_v1_create_session(g_cap_mgr, src, 0);
    ext_image_copy_capture_session_v1_add_listener(sess, &sess_listener, wi);

    while (wi->session_done == 0) {
        if (wl_display_dispatch(g_disp) < 0) break;
    }
    if (wi->session_done < 0 || !wi->has_fmt || wi->width == 0 || wi->height == 0) {
        ext_image_copy_capture_session_v1_destroy(sess);
        ext_image_capture_source_v1_destroy(src);
        return 0;
    }

    uint32_t stride = wi->width * 4;
    size_t size = (size_t)stride * wi->height;
    int fd = memfd_create("aphelio_winshot", MFD_CLOEXEC);
    if (fd < 0 || ftruncate(fd, (off_t)size) < 0) {
        if (fd >= 0) close(fd);
        ext_image_copy_capture_session_v1_destroy(sess);
        ext_image_capture_source_v1_destroy(src);
        return 0;
    }
    uint8_t *map = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    struct wl_shm_pool *pool = wl_shm_create_pool(g_shm, fd, (int32_t)size);
    struct wl_buffer *buf = wl_shm_pool_create_buffer(pool, 0, (int32_t)wi->width, (int32_t)wi->height, (int32_t)stride, wi->shm_fmt);

    struct ext_image_copy_capture_frame_v1 *frm = ext_image_copy_capture_session_v1_create_frame(sess);
    ext_image_copy_capture_frame_v1_add_listener(frm, &frm_listener, wi);
    ext_image_copy_capture_frame_v1_attach_buffer(frm, buf);
    ext_image_copy_capture_frame_v1_damage_buffer(frm, 0, 0, (int32_t)wi->width, (int32_t)wi->height);
    ext_image_copy_capture_frame_v1_capture(frm);

    while (!wi->frame_done) {
        if (wl_display_dispatch(g_disp) < 0) break;
    }

    int ok = 0;
    if (wi->frame_ok && map != MAP_FAILED) {
        char s_app[128], s_title[128];
        sanitize(wi->app_id, s_app, sizeof(s_app));
        sanitize(wi->title, s_title, sizeof(s_title));

        uint32_t step = (wi->width > 960) ? 2 : 1;
        uint32_t ow = wi->width / step;
        uint32_t oh = wi->height / step;
        uint8_t *rgb = malloc((size_t)ow * oh * 3);
        if (rgb) {
            int is_bgr = (wi->shm_fmt == WL_SHM_FORMAT_ARGB8888 || wi->shm_fmt == WL_SHM_FORMAT_XRGB8888);
            size_t k = 0;
            for (uint32_t y = 0; y < oh; y++) {
                const uint8_t *row = map + (size_t)(y * step) * stride;
                for (uint32_t x = 0; x < ow; x++) {
                    const uint8_t *px = row + (size_t)(x * step) * 4;
                    if (is_bgr) {
                        rgb[k++] = px[2];
                        rgb[k++] = px[1];
                        rgb[k++] = px[0];
                    } else {
                        rgb[k++] = px[0];
                        rgb[k++] = px[1];
                        rgb[k++] = px[2];
                    }
                }
            }
            char path[512];
            snprintf(path, sizeof(path), "/tmp/aphelio-win-%s.ppm", s_app);
            FILE *fp = fopen(path, "wb");
            if (fp) {
                fprintf(fp, "P6\n%u %u\n255\n", ow, oh);
                fwrite(rgb, 1, (size_t)ow * oh * 3, fp);
                fclose(fp);
                ok = 1;
            }
            free(rgb);
        }
    }

    ext_image_copy_capture_frame_v1_destroy(frm);
    wl_buffer_destroy(buf);
    wl_shm_pool_destroy(pool);
    if (map != MAP_FAILED) munmap(map, size);
    close(fd);
    ext_image_copy_capture_session_v1_destroy(sess);
    ext_image_capture_source_v1_destroy(src);
    return ok;
}

int main(void) {
    g_disp = wl_display_connect(NULL);
    if (!g_disp) return 1;
    struct wl_registry *reg = wl_display_get_registry(g_disp);
    wl_registry_add_listener(reg, &reg_listener, NULL);
    wl_display_roundtrip(g_disp);
    wl_display_roundtrip(g_disp);

    int captured = 0;
    for (int i = 0; i < g_win_count; i++) {
        captured += capture_window(&g_wins[i]);
    }
    printf("WINSHOT_CAPTURED %d/%d\n", captured, g_win_count);
    wl_display_disconnect(g_disp);
    return 0;
}

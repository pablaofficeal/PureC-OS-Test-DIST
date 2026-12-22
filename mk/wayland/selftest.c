#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>
#include <wayland-client.h>
#include <wayland-server.h>
static struct wl_display *server;
static int commits, sum_ok, resized_ok, sigterm_seen;
static struct wl_resource *pending;
static void s_destroy(struct wl_client *c, struct wl_resource *r)
{
    (void)c;
    wl_resource_destroy(r);
}
static void s_attach(struct wl_client *c, struct wl_resource *r, struct wl_resource *b, int32_t x,
                     int32_t y)
{
    (void)c;
    (void)r;
    (void)x;
    (void)y;
    pending = b;
}
static void s_damage(struct wl_client *c, struct wl_resource *r, int32_t x, int32_t y, int32_t w,
                     int32_t h)
{
    (void)c;
    (void)r;
    (void)x;
    (void)y;
    (void)w;
    (void)h;
}
static void s_frame(struct wl_client *c, struct wl_resource *r, uint32_t id)
{
    (void)r;
    struct wl_resource *cb = wl_resource_create(c, &wl_callback_interface, 1, id);
    wl_callback_send_done(cb, 42);
    wl_resource_destroy(cb);
}
static void s_region(struct wl_client *c, struct wl_resource *r, struct wl_resource *g)
{
    (void)c;
    (void)r;
    (void)g;
}
static void s_commit(struct wl_client *c, struct wl_resource *r)
{
    (void)c;
    (void)r;
    struct wl_shm_buffer *b = pending ? wl_shm_buffer_get(pending) : 0;
    if (!b)
        return;
    int w = wl_shm_buffer_get_width(b), h = wl_shm_buffer_get_height(b);
    uint32_t *p;
    int good = 1;
    wl_shm_buffer_begin_access(b);
    p = wl_shm_buffer_get_data(b);
    for (int i = 0; i < w * h; i++)
        if (p[i] != (0xff000000u | (uint32_t)i))
            good = 0;
    wl_shm_buffer_end_access(b);
    commits++;
    if (w == 64)
        sum_ok = good;
    else
        resized_ok = good;
    wl_buffer_send_release(pending);
}
static const struct wl_surface_interface surface_impl = {.destroy = s_destroy,
                                                         .attach = s_attach,
                                                         .damage = s_damage,
                                                         .frame = s_frame,
                                                         .set_opaque_region = s_region,
                                                         .set_input_region = s_region,
                                                         .commit = s_commit};
static void c_surface(struct wl_client *c, struct wl_resource *r, uint32_t id)
{
    struct wl_resource *s =
        wl_resource_create(c, &wl_surface_interface, wl_resource_get_version(r), id);
    wl_resource_set_implementation(s, &surface_impl, 0, 0);
}
static void c_region(struct wl_client *c, struct wl_resource *r, uint32_t id)
{
    (void)c;
    (void)r;
    (void)id;
}
static const struct wl_compositor_interface comp_impl = {.create_surface = c_surface,
                                                         .create_region = c_region};
static void bind_comp(struct wl_client *c, void *d, uint32_t v, uint32_t id)
{
    (void)d;
    struct wl_resource *r = wl_resource_create(c, &wl_compositor_interface, (int)v, id);
    wl_resource_set_implementation(r, &comp_impl, 0, 0);
}
static int on_term(int sig, void *d)
{
    (void)sig;
    (void)d;
    sigterm_seen = 1;
    wl_display_terminate(server);
    return 0;
}
static struct wl_compositor *comp;
static struct wl_shm *shm;
static int frames;
static void g_add(void *d, struct wl_registry *r, uint32_t n, const char *i, uint32_t v)
{
    (void)d;
    (void)v;
    if (!strcmp(i, "wl_compositor"))
        comp = wl_registry_bind(r, n, &wl_compositor_interface, 1);
    if (!strcmp(i, "wl_shm"))
        shm = wl_registry_bind(r, n, &wl_shm_interface, 1);
}
static void g_del(void *d, struct wl_registry *r, uint32_t n)
{
    (void)d;
    (void)r;
    (void)n;
}
static const struct wl_registry_listener reg = {g_add, g_del};
static void f_done(void *d, struct wl_callback *c, uint32_t t)
{
    (void)d;
    if (t == 42)
        frames++;
    wl_callback_destroy(c);
}
static const struct wl_callback_listener fl = {f_done};
static int client(const char *name)
{
    struct wl_display *d = wl_display_connect(name);
    if (!d)
    {
        printf("wayland-selftest client connect FAIL errno=%d\n", errno);
        return 1;
    }
    struct wl_registry *r = wl_display_get_registry(d);
    wl_registry_add_listener(r, &reg, 0);
    wl_display_roundtrip(d);
    if (!comp || !shm)
    {
        printf("wayland-selftest client globals FAIL\n");
        return 2;
    }
    int fd = memfd_create("pool", MFD_CLOEXEC | MFD_ALLOW_SEALING);
    size_t a = 64 * 64 * 4, b = 512 * 512 * 4;
    ftruncate(fd, (long)a);
    uint32_t *p = mmap(0, b, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    for (int i = 0; i < 64 * 64; i++)
        p[i] = 0xff000000u | (uint32_t)i;
    struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, (int)a);
    struct wl_buffer *buf = wl_shm_pool_create_buffer(pool, 0, 64, 64, 256, WL_SHM_FORMAT_XRGB8888);
    struct wl_surface *s = wl_compositor_create_surface(comp);
    wl_callback_add_listener(wl_surface_frame(s), &fl, 0);
    wl_surface_attach(s, buf, 0, 0);
    wl_surface_damage(s, 0, 0, 64, 64);
    wl_surface_commit(s);
    if (wl_display_roundtrip(d) < 0)
        return 3;
    ftruncate(fd, (long)b);
    for (int i = 0; i < 512 * 512; i++)
        p[i] = 0xff000000u | (uint32_t)i;
    wl_shm_pool_resize(pool, (int)b);
    struct wl_buffer *big =
        wl_shm_pool_create_buffer(pool, 0, 512, 512, 2048, WL_SHM_FORMAT_XRGB8888);
    wl_surface_attach(s, big, 0, 0);
    wl_surface_commit(s);
    if (wl_display_roundtrip(d) < 0)
    {
        printf("wayland-selftest client error %d\n", wl_display_get_error(d));
        return 4;
    }
    wl_display_disconnect(d);
    return frames == 1 ? 0 : 5;
}
#define T(n, o)                                                                                    \
    do                                                                                             \
    {                                                                                              \
        int k = (o);                                                                               \
        printf("wayland-selftest %-28s %s\n", n, k ? "PASS" : "FAIL");                                       \
        bad += !k;                                                                                 \
    } while (0)
int main(void)
{
    int bad = 0;
    setvbuf(stdout, 0, _IONBF, 0);
    setenv("XDG_RUNTIME_DIR", "/tmp", 1);
    server = wl_display_create();
    T("display", server != 0);
    const char *name = wl_display_add_socket_auto(server);
    T("socket", name != 0);
    if (!name)
        return 1;
    struct wl_display *two = wl_display_create();
    const char *n2 = wl_display_add_socket_auto(two);
    T("second gets other name", n2 && strcmp(n2, name));
    wl_display_destroy(two);
    wl_display_init_shm(server);
    wl_global_create(server, &wl_compositor_interface, 1, 0, bind_comp);
    T("signal source",
      wl_event_loop_add_signal(wl_display_get_event_loop(server), SIGTERM, on_term, 0) != 0);
    pid_t parent = getpid();
    pid_t kid = fork();
    if (!kid)
    {
        int rc = client(name);
        kill(parent, SIGTERM);
        _exit(rc);
    }
    alarm(20);
    wl_display_run(server);
    int st = -1;
    waitpid(kid, &st, 0);
    T("client exit", WIFEXITED(st) && WEXITSTATUS(st) == 0);
    if (st)
        printf("wayland-selftest status=%x\n", st);
    T("commits", commits == 2);
    T("buffer pixels", sum_ok);
    T("resized pool pixels", resized_ok);
    T("terminated by signalfd", sigterm_seen);
    wl_display_destroy_clients(server);
    wl_display_destroy(server);
    printf("wayland-selftest done failures=%d\n", bad);
    return bad;
}

// Hide "typing..." from the other side.
// The app reports typing through one Swift protocol method. Its entry in the
// protocol's function table is replaced with a function that does nothing.
// Offsets are for KakaoTalk 26.10.0; on any other build the checks fail and
// nothing is changed.

extern unsigned int mach_task_self_;
int vm_protect(unsigned int task, unsigned long addr, unsigned long size, int set_max, int prot);
unsigned int _dyld_image_count(void);
const char *_dyld_get_image_name(unsigned int i);
const void *_dyld_get_image_header(unsigned int i);
char *strstr(const char *a, const char *b);

typedef struct objc_class *Class;
typedef struct objc_object *id;
typedef struct objc_selector *SEL;
Class objc_getClass(const char *name);
SEL sel_registerName(const char *name);
void objc_msgSend(void);

#define SLOT_OFFSET  0x7a142a0UL // table entry for onTypingAction(type:)
#define THUNK_OFFSET 0x0d4cf38UL // the function the entry points to

// Shown on the settings screen, so it can be checked without a second account.
int ktp_typing_hooked;
int ktp_typing_blocked;

static void ignore_typing(void) { ktp_typing_blocked++; }

// Settings screen switch (KaTalkPlus.m).
static int setting(const char *name, int fallback) {
    id ud = ((id (*)(id, SEL))objc_msgSend)((id)objc_getClass("NSUserDefaults"), sel_registerName("standardUserDefaults"));
    id key = ((id (*)(id, SEL, const char *))objc_msgSend)((id)objc_getClass("NSString"),
                sel_registerName("stringWithUTF8String:"), name);
    id val = ((id (*)(id, SEL, id))objc_msgSend)(ud, sel_registerName("objectForKey:"), key);
    if (!val) return fallback;
    return ((signed char (*)(id, SEL))objc_msgSend)(val, sel_registerName("boolValue")) != 0;
}

static const char *app_image(void) {
    static const char suffix[] = "/KakaoTalk.app/KakaoTalk";
    for (unsigned int i = 0; i < _dyld_image_count(); i++) {
        const char *name = _dyld_get_image_name(i);
        const char *hit = name ? strstr(name, suffix) : 0;
        if (hit && !hit[sizeof suffix - 1]) return _dyld_get_image_header(i);
    }
    return 0;
}

__attribute__((constructor))
static void hide_typing_init(void) {
    if (!setting("ktp_hide_typing", 1)) return;
    const char *base = app_image();
    if (!base) return;

    static const unsigned int expected[] = { 0xa9be4ff4, 0xa9017bfd, 0x910043fd, 0xf9400294, 0x97ffff50 };
    const unsigned int *code = (const unsigned int *)(base + THUNK_OFFSET);
    void **slot = (void **)(base + SLOT_OFFSET);
    // Check the table entry first: it is the cheaper sign of another app version.
    if (*slot != (const void *)code) return;
    for (unsigned int i = 0; i < sizeof expected / sizeof expected[0]; i++)
        if (code[i] != expected[i]) return;

    unsigned long page = (unsigned long)slot & ~0x3fffUL; // 16 KB pages
    if (vm_protect(mach_task_self_, page, 0x4000, 0, 0x1 | 0x2 | 0x10) != 0) return; // RW, copy
    *slot = (void *)ignore_typing;
    vm_protect(mach_task_self_, page, 0x4000, 0, 0x1);
    ktp_typing_hooked = 1;
}

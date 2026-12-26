// Hide "typing..." from the other side.
// The app reports typing through one Swift protocol method. Its entry in the
// protocol's function table is replaced with a function that does nothing.
// Offsets are listed per KakaoTalk version; on any other build the checks fail
// and nothing is changed.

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

// slot: table entry for onTypingAction(type:), thunk: the function it points to
static const struct { unsigned long slot, thunk; } builds[] = {
    { 0x7a142a0UL, 0x0d4cf38UL }, // 26.10.0
    { 0x7c53618UL, 0x0df3994UL }, // 26.11.2
};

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

// Bytes from the start of the image to the end of its last mapped segment
// before __LINKEDIT.
static unsigned long image_size(const char *base) {
    const unsigned int *header = (const unsigned int *)base;
    const char *command = base + 32;
    unsigned long first = 0, end = 0;
    for (unsigned int c = 0; c < header[4]; c++, command += ((const unsigned int *)command)[1]) {
        if (*(const unsigned int *)command != 0x19) continue; // LC_SEGMENT_64
        const char *name = command + 8;
        unsigned long address = *(const unsigned long *)(command + 24), length = *(const unsigned long *)(command + 32);
        if (strstr(name, "__TEXT") == name) first = address;
        else if (strstr(name, "__DATA") == name && address + length > end) end = address + length;
    }
    return end > first ? end - first : 0;
}

__attribute__((constructor))
static void hide_typing_init(void) {
    if (!setting("ktp_hide_typing", 1)) return;
    const char *base = app_image();
    if (!base) return;

    static const unsigned int expected[] = { 0xa9be4ff4, 0xa9017bfd, 0x910043fd, 0xf9400294, 0x97ffff50 };
    // The size of the app file differs between versions, so an offset from one
    // version may lie outside another: check it against the image size first.
    unsigned long size = image_size(base);
    void **slot = 0;
    for (unsigned int b = 0; b < sizeof builds / sizeof builds[0] && !slot; b++) {
        if (builds[b].slot + sizeof(void *) > size) continue;
        const unsigned int *code = (const unsigned int *)(base + builds[b].thunk);
        void **entry = (void **)(base + builds[b].slot);
        // Check the table entry first: it is the cheaper sign of another version.
        if (*entry != (const void *)code) continue;
        unsigned int i = 0;
        while (i < sizeof expected / sizeof expected[0] && code[i] == expected[i]) i++;
        if (i == sizeof expected / sizeof expected[0]) slot = entry;
    }
    if (!slot) return;

    unsigned long page = (unsigned long)slot & ~0x3fffUL; // 16 KB pages
    if (vm_protect(mach_task_self_, page, 0x4000, 0, 0x1 | 0x2 | 0x10) != 0) return; // RW, copy
    *slot = (void *)ignore_typing;
    vm_protect(mach_task_self_, page, 0x4000, 0, 0x1);
    ktp_typing_hooked = 1;
}

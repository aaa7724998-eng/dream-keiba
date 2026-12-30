// Godot 外掛：NameVoice.open(位元組) → bool；NameVoice.speak(音素編號, 語氣, 起伏, 長度) → 16 位元聲音資料
#include "name_voice.h"
#include "gdextension_interface.h"
#define EXPORT extern "C" __attribute__((visibility("default")))
static GDExtensionClassLibraryPtr lib;
static GDExtensionInterfaceStringNameNewWithLatin1Chars sn_new; static GDExtensionInterfaceClassdbConstructObject2 construct; static GDExtensionInterfaceObjectSetInstance set_instance;
static GDExtensionInterfaceClassdbRegisterExtensionClass5 reg_class; static GDExtensionInterfaceClassdbRegisterExtensionClassMethod reg_method; static GDExtensionInterfaceClassdbUnregisterExtensionClass unreg;
static GDExtensionInterfacePackedByteArrayOperatorIndexConst bytes_at; static GDExtensionInterfacePackedByteArrayOperatorIndex bytes_put; static GDExtensionInterfacePackedInt32ArrayOperatorIndexConst ints_at;
static GDExtensionPtrBuiltInMethod bytes_size, ints_size, bytes_resize;
static GDExtensionVariantFromTypeConstructorFunc from_bool, from_bytes; static GDExtensionTypeFromVariantConstructorFunc to_bytes, to_ints, to_int, to_float;
static GDExtensionPtrConstructor bytes_new; static GDExtensionPtrDestructor bytes_del, ints_del;
static void *g_empty_str = nullptr;
struct SN { void *p = nullptr; SN(const char *s) { sn_new(&p, s, false); } };
struct Pack { void *a[2] = {nullptr, nullptr}; };
static int64_t size_of(GDExtensionPtrBuiltInMethod f, const void *a) { int64_t n = 0; f(const_cast<void *>(a), nullptr, &n, 0); return n; }

static bool do_open(void *self, const void *b) { nv::Model m; int64_t n = size_of(bytes_size, b); bool ok = n > 8 && m.load(bytes_at(b, 0), (size_t)n); if (ok) *(nv::Model *)self = std::move(m); return ok; }
static void do_speak(void *self, const void *ids, int64_t tone, double noise, double length, void *ret) {      // ret 是已建立的空陣列
	int64_t n = size_of(ints_size, ids); if (n < 2) return;
	const int32_t *I = ints_at(ids, 0); uint32_t seed = 7; for (int64_t i = 0; i < n; i++) seed = seed * 31 + (uint32_t)I[i];
	nv::V y = nv::run(*(nv::Model *)self, I, (int)n, (int)tone, (float)noise, (float)length, seed); if (y.empty()) return;
	int64_t k = (int64_t)y.size() * 2, r = 0; const void *a[1] = {&k}; bytes_resize(ret, a, &r, 1); uint8_t *o = bytes_put(ret, 0);
	for (size_t i = 0; i < y.size(); i++) { int16_t s = (int16_t)std::lround(std::max(-1.0f, std::min(1.0f, y[i])) * 32767.0f); memcpy(o + i * 2, &s, 2); }
}
static void open_p(void *, void *self, const GDExtensionConstTypePtr *a, void *r) { *(GDExtensionBool *)r = do_open(self, a[0]); }
static void speak_p(void *, void *self, const GDExtensionConstTypePtr *a, void *r) { do_speak(self, a[0], *(const int64_t *)a[1], *(const double *)a[2], *(const double *)a[3], r); }
static bool few(GDExtensionInt n, int want, GDExtensionCallError *e) { if (n == want) { e->error = GDEXTENSION_CALL_OK; return false; } e->error = n < want ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS; e->expected = want; return true; }
static void open_c(void *, void *self, const GDExtensionConstVariantPtr *a, GDExtensionInt n, void *r, GDExtensionCallError *e) { if (few(n, 1, e)) return; Pack b; to_bytes(&b, const_cast<void *>(a[0])); GDExtensionBool ok = do_open(self, &b); bytes_del(&b); from_bool(r, &ok); }
static void speak_c(void *, void *self, const GDExtensionConstVariantPtr *a, GDExtensionInt n, void *r, GDExtensionCallError *e) {
	if (few(n, 4, e)) return;
	Pack i, o; int64_t t; double s, l; to_ints(&i, const_cast<void *>(a[0])); to_int(&t, const_cast<void *>(a[1])); to_float(&s, const_cast<void *>(a[2])); to_float(&l, const_cast<void *>(a[3]));
	bytes_new(&o, nullptr); do_speak(self, &i, t, s, l, &o); from_bytes(r, &o); bytes_del(&o); ints_del(&i);
}
static GDExtensionObjectPtr make(void *, GDExtensionBool) { static SN me("NameVoice"), base("RefCounted"); GDExtensionObjectPtr o = construct(&base.p); set_instance(o, &me.p, new nv::Model()); return o; }
static void kill(void *, void *p) { delete (nv::Model *)p; }
static void method(const char *name, GDExtensionClassMethodCall c, GDExtensionClassMethodPtrCall p, GDExtensionVariantType ret, int n, const GDExtensionVariantType *types, const char *const *names) {
	static SN cls("NameVoice"), none("");
	SN m(name); GDExtensionPropertyInfo args[4]; GDExtensionClassMethodArgumentMetadata meta[4]; std::vector<SN> keep; keep.reserve(4);
	for (int i = 0; i < n; i++) { keep.emplace_back(names[i]); args[i] = {types[i], &keep[i].p, &none.p, 0, &g_empty_str, 6}; meta[i] = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE; }
	GDExtensionPropertyInfo r = {ret, &none.p, &none.p, 0, &g_empty_str, 6}; GDExtensionClassMethodInfo info = {}; info.name = &m.p; info.call_func = c; info.ptrcall_func = p; info.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT; info.has_return_value = true; info.return_value_info = &r; info.argument_count = n; info.arguments_info = args; info.arguments_metadata = meta;
	reg_method(lib, &cls.p, &info);
}
static void init(void *, GDExtensionInitializationLevel l) {
	if (l != GDEXTENSION_INITIALIZATION_SCENE) return;
	SN me("NameVoice"), base("RefCounted"); GDExtensionClassCreationInfo5 c = {}; c.is_exposed = true; c.create_instance_func = make; c.free_instance_func = kill; reg_class(lib, &me.p, &base.p, &c);
	const GDExtensionVariantType a1[] = {GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY}, a2[] = {GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY, GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_FLOAT}; const char *n1[] = {"data"}, *n2[] = {"ids", "tone", "noise", "length"};
	method("open", open_c, open_p, GDEXTENSION_VARIANT_TYPE_BOOL, 1, a1, n1); method("speak", speak_c, speak_p, GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, 4, a2, n2);
}
static void deinit(void *, GDExtensionInitializationLevel l) { if (l == GDEXTENSION_INITIALIZATION_SCENE) { SN me("NameVoice"); unreg(lib, &me.p); } }
EXPORT GDExtensionBool name_voice_init(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr l, GDExtensionInitialization *r) {
	lib = l;
#define G(v, T, n) v = (T)get(n); if (!v) return false
	G(sn_new, GDExtensionInterfaceStringNameNewWithLatin1Chars, "string_name_new_with_latin1_chars"); G(construct, GDExtensionInterfaceClassdbConstructObject2, "classdb_construct_object2"); G(set_instance, GDExtensionInterfaceObjectSetInstance, "object_set_instance");
	G(reg_class, GDExtensionInterfaceClassdbRegisterExtensionClass5, "classdb_register_extension_class5"); G(reg_method, GDExtensionInterfaceClassdbRegisterExtensionClassMethod, "classdb_register_extension_class_method"); G(unreg, GDExtensionInterfaceClassdbUnregisterExtensionClass, "classdb_unregister_extension_class");
	G(bytes_at, GDExtensionInterfacePackedByteArrayOperatorIndexConst, "packed_byte_array_operator_index_const"); G(bytes_put, GDExtensionInterfacePackedByteArrayOperatorIndex, "packed_byte_array_operator_index"); G(ints_at, GDExtensionInterfacePackedInt32ArrayOperatorIndexConst, "packed_int32_array_operator_index_const");
	GDExtensionInterfaceVariantGetPtrBuiltinMethod bm; GDExtensionInterfaceGetVariantFromTypeConstructor vf; GDExtensionInterfaceGetVariantToTypeConstructor vt; GDExtensionInterfaceVariantGetPtrConstructor vc; GDExtensionInterfaceVariantGetPtrDestructor vd;
	G(bm, GDExtensionInterfaceVariantGetPtrBuiltinMethod, "variant_get_ptr_builtin_method"); G(vf, GDExtensionInterfaceGetVariantFromTypeConstructor, "get_variant_from_type_constructor"); G(vt, GDExtensionInterfaceGetVariantToTypeConstructor, "get_variant_to_type_constructor"); G(vc, GDExtensionInterfaceVariantGetPtrConstructor, "variant_get_ptr_constructor"); G(vd, GDExtensionInterfaceVariantGetPtrDestructor, "variant_get_ptr_destructor");
	SN size("size"), resize("resize"); const auto B = GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, I = GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY;
	bytes_size = bm(B, &size.p, 3173160232); ints_size = bm(I, &size.p, 3173160232); bytes_resize = bm(B, &resize.p, 848867239); if (!bytes_size || !ints_size || !bytes_resize) return false;
	from_bool = vf(GDEXTENSION_VARIANT_TYPE_BOOL); from_bytes = vf(B); to_bytes = vt(B); to_ints = vt(I); to_int = vt(GDEXTENSION_VARIANT_TYPE_INT); to_float = vt(GDEXTENSION_VARIANT_TYPE_FLOAT); bytes_new = vc(B, 0); bytes_del = vd(B); ints_del = vd(I);
	vc(GDEXTENSION_VARIANT_TYPE_STRING, 0)(&g_empty_str, nullptr);
	r->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE; r->userdata = nullptr; r->initialize = init; r->deinitialize = deinit; return true;
}

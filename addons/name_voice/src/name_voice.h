// 播報員唸馬名：小型 VITS 推論（文字編碼 → 長度 → 流 → 解碼）。只用標準函式庫，由編譯器向量化。
#pragma once
#include <cstdint>
#include <cstring>
#include <cmath>
#include <vector>
#include <string>
#include <map>
#include <random>
#include <algorithm>
namespace nv {
typedef std::vector<float> V;
struct Ten { int d[3]; V v; };
static float half(uint16_t h) {
	uint32_t s = (h & 0x8000u) << 16, e = (h >> 10) & 31, m = h & 1023, r; float f;
	if (e == 0) { f = m / 16777216.0f; return s ? -f : f; }
	r = s | ((e + 112) << 23) | (m << 13); memcpy(&f, &r, 4); return f;
}
struct Mat { int c = 0, t = 0; V v; Mat() {} Mat(int c_, int t_) : c(c_), t(t_), v((size_t)c_ * t_, 0.0f) {} float *r(int i) { return v.data() + (size_t)i * t; } const float *r(int i) const { return v.data() + (size_t)i * t; } };
struct Model {
	std::map<std::string, Ten> w;
	bool load(const uint8_t *p, size_t n) {
		const uint8_t *e = p + n; if (n < 8 || memcmp(p, "NV01", 4)) return false;
		uint32_t k; memcpy(&k, p + 4, 4); p += 8;
		while (k--) {
			if (e - p < 16) return false;
			uint32_t l; int32_t d[3]; memcpy(&l, p, 4); memcpy(d, p + 4, 12); p += 16;
			if (l > 200 || d[0] < 1 || d[1] < 1 || d[2] < 1) return false;
			size_t c = (size_t)d[0] * d[1] * d[2]; if ((size_t)(e - p) < l + c * 2) return false;
			Ten &t = w[std::string((const char *)p, l)]; p += l; memcpy(t.d, d, 12); t.v.resize(c);
			for (size_t i = 0; i < c; i++) { uint16_t h; memcpy(&h, p + i * 2, 2); t.v[i] = half(h); }
			p += c * 2;
		}
		return true;
	}
	const Ten &g(const std::string &n) const { static const Ten none = {{0, 0, 0}, {}}; auto i = w.find(n); return i == w.end() ? none : i->second; }
	bool has(const std::string &n) const { return w.count(n) > 0; }
};
static void axpy(float *__restrict y, const float *__restrict x, float a, int n) { for (int i = 0; i < n; i++) y[i] += a * x[i]; }
static Mat conv(const Model &m, const std::string &n, const Mat &x, int dil = 1) {
	const Ten &w = m.g(n + ".weight"), &b = m.g(n + ".bias"); int O = w.d[0], I = w.d[1], K = w.d[2], T = x.t, pad = (K - 1) * dil / 2; Mat y(O, T);
	for (int o = 0; o < O; o++) {
		float *Y = y.r(o); if (!b.v.empty()) std::fill(Y, Y + T, b.v[o]);
		for (int i = 0; i < I; i++) { const float *X = x.r(i), *W = &w.v[((size_t)o * I + i) * K];
			for (int k = 0; k < K; k++) { int s = k * dil - pad, a = std::max(0, -s), e = std::min(T, T - s); if (e > a) axpy(Y + a, X + a + s, W[k], e - a); } }
	}
	return y;
}
static Mat up(const Model &m, const std::string &n, const Mat &x, int st, int pad) {      // 權重 [入, 出, K]
	const Ten &w = m.g(n + ".weight"), &b = m.g(n + ".bias"); int I = w.d[0], O = w.d[1], K = w.d[2], T = (x.t - 1) * st + K; Mat y(O, T - 2 * pad); V z(T);
	V part(x.t);
	for (int o = 0; o < O; o++) {
		std::fill(z.begin(), z.end(), b.v.empty() ? 0.0f : b.v[o]);
		for (int k = 0; k < K; k++) { std::fill(part.begin(), part.end(), 0.0f); for (int i = 0; i < I; i++) axpy(part.data(), x.r(i), w.v[((size_t)i * O + o) * K + k], x.t); for (int t = 0; t < x.t; t++) z[t * st + k] += part[t]; }
		std::copy(z.begin() + pad, z.end() - pad, y.r(o));
	}
	return y;
}
static void lrelu(Mat &x) { for (float &q : x.v) q = q > 0 ? q : q * 0.1f; }
static void norm(const Model &m, const std::string &n, Mat &x) {
	const V &g = m.g(n + ".gamma").v, &b = m.g(n + ".beta").v;
	for (int t = 0; t < x.t; t++) { double a = 0, s = 0; for (int c = 0; c < x.c; c++) a += x.r(c)[t]; a /= x.c; for (int c = 0; c < x.c; c++) { double q = x.r(c)[t] - a; s += q * q; } float k = 1.0f / std::sqrt((float)(s / x.c) + 1e-5f); for (int c = 0; c < x.c; c++) x.r(c)[t] = (x.r(c)[t] - (float)a) * k * g[c] + b[c]; }
}
static void add(Mat &x, const Mat &y) { for (size_t i = 0; i < x.v.size(); i++) x.v[i] += y.v[i]; }
static void bias(Mat &x, const float *b) { for (int c = 0; c < x.c; c++) for (int t = 0; t < x.t; t++) x.r(c)[t] += b[c]; }
static Mat attn(const Model &m, const std::string &n, const Mat &x) {
	const int H = 2, W = 4; int D = x.c / H, T = x.t; Mat q = conv(m, n + ".conv_q", x), k = conv(m, n + ".conv_k", x), v = conv(m, n + ".conv_v", x), o(x.c, T); const V &ek = m.g(n + ".emb_rel_k").v, &ev = m.g(n + ".emb_rel_v").v; float sc = 1.0f / std::sqrt((float)D); V a(T);
	for (int h = 0; h < H; h++) for (int t = 0; t < T; t++) {
		float mx = -1e30f; for (int s = 0; s < T; s++) { float z = 0; int r = s - t; for (int d = 0; d < D; d++) z += q.r(h * D + d)[t] * (k.r(h * D + d)[s] + (std::abs(r) <= W ? ek[(r + W) * D + d] : 0.0f)); a[s] = z * sc; mx = std::max(mx, a[s]); }
		float sum = 0; for (float &z : a) { z = std::exp(z - mx); sum += z; }
		for (int d = 0; d < D; d++) { float z = 0; for (int s = 0; s < T; s++) { int r = s - t; z += a[s] * (v.r(h * D + d)[s] + (std::abs(r) <= W ? ev[(r + W) * D + d] : 0.0f)); } o.r(h * D + d)[t] = z / sum; }
	}
	return conv(m, n + ".conv_o", o);
}
static Mat coupling(const Model &m, const std::string &n, const Mat &x, int tone) {
	int T = x.t; Mat a(96, T); std::copy(x.v.begin(), x.v.begin() + a.v.size(), a.v.begin()); Mat h = conv(m, n + ".pre", a), o(192, T); const V &G = m.g(n + ".g").v; const float *g = &G[(size_t)tone * 1536];
	for (int i = 0; i < 4; i++) {
		Mat y = conv(m, n + ".in" + std::to_string(i), h, 1 << i); bias(y, g + i * 384); Mat z(192, T);
		for (int c = 0; c < 192; c++) { float *A = y.r(c), *B = y.r(c + 192), *Z = z.r(c); for (int t = 0; t < T; t++) Z[t] = std::tanh(A[t]) / (1.0f + std::exp(-B[t])); }
		Mat r = conv(m, n + ".rs" + std::to_string(i), z);
		if (i < 3) { for (size_t q = 0; q < h.v.size(); q++) h.v[q] += r.v[q]; for (size_t q = 0; q < o.v.size(); q++) o.v[q] += r.v[h.v.size() + q]; } else add(o, r);
	}
	Mat p = conv(m, n + ".post", o), y = x; for (size_t q = 0; q < p.v.size(); q++) y.v[a.v.size() + q] -= p.v[q];
	return y;
}
static void film(Mat &x, const float *g) { for (int c = 0; c < x.c; c++) { float a = 1.0f / (1.0f + std::exp(-g[c])) + 0.5f, b = g[x.c + c]; float *X = x.r(c); for (int t = 0; t < x.t; t++) X[t] = X[t] * a + b; } }
static Mat blocks(const Model &m, const Mat &x, int from) {
	static const int DIL[3][2] = {{1, 2}, {2, 6}, {3, 12}}; Mat s(x.c, x.t);
	for (int k = 0; k < 3; k++) { Mat y = x; for (int j = 0; j < 2; j++) { Mat z = y; lrelu(z); add(y, conv(m, "dec.rb" + std::to_string(from + k) + "." + std::to_string(j), z, DIL[k][j])); } add(s, y); }
	for (float &q : s.v) q /= 3.0f;
	return s;
}
// ids：音素編號；tone：0 到 3 的激昂程度；回傳 22050 Hz 單聲道
static V run(const Model &m, const int32_t *ids, int n, int tone, float noise, float length, uint32_t seed) {
	const Ten &emb = m.g("emb"); V out; if (n < 2 || n > 400 || emb.v.empty() || tone < 0 || tone > 3) return out;
	Mat x(192, n); for (int t = 0; t < n; t++) { if (ids[t] < 0 || ids[t] >= emb.d[0]) return out; for (int c = 0; c < 192; c++) x.r(c)[t] = emb.v[ids[t] * 192 + c] * 13.856406f; }
	for (int l = 0; l < 6; l++) { std::string p = "enc" + std::to_string(l); add(x, attn(m, p + ".a", x)); norm(m, p + ".n1", x); Mat y = conv(m, p + ".f1", x); for (float &q : y.v) q = q > 0 ? q : 0; add(x, conv(m, p + ".f2", y)); norm(m, p + ".n2", x); }
	bias(x, &m.g("enc.g").v[tone * 192]); Mat st = conv(m, "enc.proj", x), d = x; bias(d, &m.g("dp.g").v[tone * 192]);
	for (int k = 1; k < 4; k++) { d = conv(m, "dp.c" + std::to_string(k), d); for (float &q : d.v) q = q > 0 ? q : 0; norm(m, "dp.n" + std::to_string(k), d); }
	d = conv(m, "dp.o", d); std::vector<int> at; for (int t = 0; t < n; t++) { int k = std::max(1, std::min(60, (int)std::lround(std::exp(d.v[t]) * length))); while (k--) at.push_back(t); }
	int T = (int)at.size(); Mat z(192, T); std::mt19937 rg(seed); std::normal_distribution<float> N;
	for (int c = 0; c < 192; c++) for (int t = 0; t < T; t++) z.r(c)[t] = st.r(c)[at[t]] + N(rg) * std::exp(st.r(c + 192)[at[t]]) * noise;
	for (int f = 6; f >= 0; f -= 2) { Mat r(192, T); for (int c = 0; c < 192; c++) std::copy(z.r(191 - c), z.r(191 - c) + T, r.r(c)); z = coupling(m, "flow" + std::to_string(f), r, tone); }
	x = conv(m, "dec.pre", z); film(x, &m.g("dec.g").v[tone * 512]); lrelu(x); x = up(m, "dec.up0", x, 4, 6); x = blocks(m, x, 0); film(x, &m.g("dec.g0").v[tone * 256]);
	lrelu(x); x = up(m, "dec.up1", x, 4, 6); x = blocks(m, x, 3); film(x, &m.g("dec.g1").v[tone * 128]); lrelu(x); x = conv(m, "dec.post", x);
	const V &ib = m.g("dec.ib").v, &sf = m.g("dec.sf").v; int L = x.t * 4; out.assign(L * 4, 0.0f); V band(L + 16);
	for (int b = 0; b < 4; b++) {
		std::fill(band.begin(), band.end(), 0.0f);
		for (int t = 0; t < x.t; t++) for (int k = 0; k < 9; k++) { float a = std::exp(x.r(b * 18 + k)[t]), p = std::sin(x.r(b * 18 + 9 + k)[t]) * 3.14159265f, re = a * std::cos(p), im = a * std::sin(p); for (int j = 0; j < 16; j++) band[t * 4 + j] += re * ib[k * 16 + j] + im * ib[(k + 9) * 16 + j]; }
		for (int t = 0; t < L; t++) { float q = band[t] * 4.0f; for (int j = 0; j < 63; j++) { int i = t * 4 + b + 31 - j; if (i >= 0 && i < L * 4) out[i] += q * sf[b * 63 + j]; } }
	}
	return out;
}
}

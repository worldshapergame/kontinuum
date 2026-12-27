// Numbers without an end, for places in the kosmos (docs/01-WORLD.md). A place is counted in units of 2^-11 m, with as many binary digits before and after the
// point as it needs. Only the processor sees these. The graphics chip gets places relative to the eye.
#pragma once
#include <cmath>
#include <cstdint>
#include <vector>

struct Big {                                                        // sum of w[i] * 2^(64 * (i + low)), two's complement: the last word says the sign
    int low = 0;
    std::vector<uint64_t> w{0};

    bool negative() const { return w.back() >> 63; }
    int high() const { return low + (int)w.size(); }
    uint64_t at(int i) const { return i < low ? 0 : i >= high() ? (negative() ? ~0ull : 0) : w[(size_t)(i - low)]; }
    uint64_t bits(int from) const {                                 // 64 binary digits, beginning with 2^from: floor(this / 2^from), its low 64
        int i = from >= 0 ? from / 64 : -((63 - from) / 64), s = from - i * 64;
        return s ? at(i) >> s | at(i + 1) << (64 - s) : at(i);
    }
    Big &tidy() {
        while (w.size() > 1 && (w.back() == 0 || w.back() == ~0ull) && (w[w.size() - 2] >> 63) == (w.back() >> 63)) w.pop_back();
        size_t n = 0;
        while (n + 1 < w.size() && w[n] == 0) n++;
        if (n) { w.erase(w.begin(), w.begin() + (long)n); low += (int)n; }
        if (w.size() == 1 && w[0] == 0) low = 0;
        return *this;
    }
    bool zero() const { for (uint64_t x : w) if (x) return false; return true; }

    static Big whole(int64_t v) { Big b; b.w[0] = (uint64_t)v; return b; }
    static Big of(double v, int e = 0) {                            // exactly v * 2^e
        Big b;
        if (v == 0 || !std::isfinite(v)) return b;
        int x;
        double m = std::frexp(v, &x);
        return whole((int64_t)std::ldexp(m, 53)).times2(x - 53 + e);
    }
    Big times2(int n) const {                                       // this * 2^n
        int words = n >= 0 ? n / 64 : -((63 - n) / 64), s = n - words * 64;
        Big b;
        b.low = low + words;
        b.w.resize(w.size() + 1);
        for (int i = 0; i <= (int)w.size(); i++) b.w[(size_t)i] = s ? at(low + i) << s | (at(low + i - 1) >> (64 - s)) : at(low + i);
        return b.tidy();
    }
    double num(int e = 0) const {                                   // this / 2^e, to 53 digits
        if (negative()) return -minus().num(e);
        double sum = 0;
        int seen = 0;
        for (int i = high() - 1; i >= low && seen < 3; i--) if (at(i) || seen) { sum += std::ldexp((double)at(i), std::max(-20000, std::min(20000, i * 64 - e))); seen++; }
        return sum;
    }
    Big minus() const {
        Big b;
        b.low = low;
        b.w.assign(w.size() + 1, 0);
        uint64_t carry = 1;
        for (int i = 0; i <= (int)w.size(); i++) { uint64_t x = ~at(low + i) + carry; carry = carry && !x; b.w[(size_t)i] = x; }
        return b.tidy();
    }
    Big plus(const Big &o) const {
        Big b;
        b.low = std::min(low, o.low);
        int n = std::max(high(), o.high()) - b.low + 1;
        b.w.resize((size_t)n);
        unsigned __int128 sum = 0;
        for (int i = 0; i < n; i++) { sum += (unsigned __int128)at(b.low + i) + o.at(b.low + i); b.w[(size_t)i] = (uint64_t)sum; sum >>= 64; }
        return b.tidy();
    }
    Big by(const Big &o) const {
        if (negative()) return minus().by(o).minus();
        if (o.negative()) return by(o.minus()).minus();
        Big b;
        b.low = low + o.low;
        b.w.assign(w.size() + o.w.size() + 1, 0);
        for (size_t i = 0; i < w.size(); i++) {
            uint64_t carry = 0;
            for (size_t j = 0; j < o.w.size(); j++) {
                unsigned __int128 x = (unsigned __int128)w[i] * o.w[j] + b.w[i + j] + carry;
                b.w[i + j] = (uint64_t)x; carry = (uint64_t)(x >> 64);
            }
            b.w[i + o.w.size()] += carry;
        }
        return b.tidy();
    }
    Big cut(int k) const {                                          // down to a multiple of 2^k
        int i = k >= 0 ? k / 64 : -((63 - k) / 64), s = k - i * 64;
        if (low > i || (low == i && !s)) return *this;
        Big b;
        b.low = i;
        int n = std::max(high() - i, 1) + 1;
        b.w.resize((size_t)n);
        for (int j = 0; j < n; j++) b.w[(size_t)j] = at(i + j);
        if (s) b.w[0] = b.w[0] >> s << s;
        return b.tidy();
    }
    friend Big operator+(const Big &a, const Big &b) { return a.plus(b); }
    friend Big operator-(const Big &a, const Big &b) { return a.plus(b.minus()); }
    friend Big operator*(const Big &a, const Big &b) { return a.by(b); }
};
struct Place { Big x[3]; };

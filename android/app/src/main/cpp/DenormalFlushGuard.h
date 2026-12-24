#ifndef PULSR_DENORMAL_FLUSH_GUARD_H
#define PULSR_DENORMAL_FLUSH_GUARD_H

#include <cstdint>

#if defined(__SSE__) || defined(_M_X64) || (defined(_M_IX86_FP) && _M_IX86_FP >= 1)
#include <xmmintrin.h>
#define PULSR_FTZ_HAS_SSE 1
#endif

namespace pulsr {

// Scoped hardware Flush-To-Zero / Denormals-Are-Zero guard for real-time audio
// render blocks. Prevents ARM/x86 microcode denormal stalls in recursive IIR
// stages during silent tails and track transitions. Allocation-free, lock-free,
// log-free, RT-safe.
struct DenormalFlushGuard {
#if defined(__aarch64__)
    uint64_t saved_;
    DenormalFlushGuard() {
        __asm__ __volatile__("mrs %0, fpcr" : "=r"(saved_));
        const uint64_t fz = saved_ | (1ULL << 24); // FPCR.FZ
        __asm__ __volatile__("msr fpcr, %0" : : "r"(fz));
    }
    ~DenormalFlushGuard() {
        __asm__ __volatile__("msr fpcr, %0" : : "r"(saved_));
    }
#elif defined(__arm__)
    uint32_t saved_;
    DenormalFlushGuard() {
        __asm__ __volatile__("vmrs %0, fpscr" : "=r"(saved_));
        const uint32_t fz = saved_ | (1u << 24); // FPSCR.FZ
        __asm__ __volatile__("vmsr fpscr, %0" : : "r"(fz));
    }
    ~DenormalFlushGuard() {
        __asm__ __volatile__("vmsr fpscr, %0" : : "r"(saved_));
    }
#elif defined(PULSR_FTZ_HAS_SSE)
    unsigned int saved_;
    DenormalFlushGuard() {
        saved_ = _mm_getcsr();
        _mm_setcsr(saved_ | 0x8040u); // MXCSR FTZ (bit 15) | DAZ (bit 6)
    }
    ~DenormalFlushGuard() { _mm_setcsr(saved_); }
#else
    DenormalFlushGuard() {}
    ~DenormalFlushGuard() {}
#endif
    DenormalFlushGuard(const DenormalFlushGuard&) = delete;
    DenormalFlushGuard& operator=(const DenormalFlushGuard&) = delete;
};

} // namespace pulsr

#endif // PULSR_DENORMAL_FLUSH_GUARD_H

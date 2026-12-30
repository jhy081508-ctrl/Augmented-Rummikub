// Offline only. Train a small strip dictionary from a raw RGBA motion study.
// Each frame remains independently seekable, including after a skipped beat.
// Build with c++ -O3 -std=c++17 or cl /std:c++17 /O2 /EHsc.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#if defined(_M_X64) || defined(__SSE2__)
#include <emmintrin.h>
#endif
#include <iostream>
#include <vector>

using Byte = unsigned char;
using Pixels = const Byte *;
using Samples = std::vector<Pixels>;
using It = Samples::iterator;

static void check(bool ok, const char *reason) {
    if (!ok) {
        std::cerr << reason << "\n";
        std::exit(1);
    }
}

// Partition sampled strips at their most variable channel. Each leaf stores
// the mean RGBA strip. Keep the tree at build time only.
template <int N> struct Book {
    struct Node {
        int left = -1, right = -1, feature = 0, split = 0, index = 0;
    };
    using Strip = std::array<Byte, N * 4>;
    std::vector<Node> tree;
    std::vector<Strip> palette;
    const int base;

    int train(It begin, It end, int start, int count, bool indexed = false) {
        int node = (int)tree.size();
        tree.emplace_back();
        int size = int(end - begin);
        tree[node].index = start;
        if (!size)
            return node;
        if (count > 1 && size > 1) {
            int sums[N * 4]{}, squares[N * 4]{};
            int step = std::max(1, size / 192);
            int n = 0;
            for (int i = 0; i < size; i += step) {
                Pixels p = begin[i];
                ++n;
                for (int k = 0; k < N * 4; ++k) {
                    sums[k] += p[k];
                    squares[k] += p[k] * p[k];
                }
            }
            double best = 0;
            int dim = 0;
            for (int k = 0; k < N * 4; ++k) {
                double var = squares[k] - double(sums[k]) * sums[k] / n;
                if (var > best) {
                    best = var;
                    dim = k;
                }
            }
            if (best > 0) {
                // Don't spend thousands of slots on a large flat background.
                int pivot = (sums[dim] + n - 1) / n;
                It middle = std::partition(begin, end, [=](Pixels p) { return p[dim] < pivot; });
                int a = int(middle - begin), b = size - a;
                if (a && b) {
                    int half = std::clamp(int(std::round(count * std::sqrt(double(a)) /
                                                         (std::sqrt(double(a)) + std::sqrt(double(b))))),
                                          1, count - 1);
                    if (indexed)
                        half = a;
                    int left = train(begin, middle, start, half, indexed);
                    int right = train(middle, end, start + half, count - half, indexed);
                    tree[node] = {left, right, dim, pivot, start};
                    return node;
                }
            }
        }
        if (indexed) {
            // Only the search tree is new. All old frames must continue to
            // address the very same strips when we replace a shot.
            tree[node].index = int((*begin - reinterpret_cast<Pixels>(palette.data())) / sizeof(Strip));
            return node;
        }
        std::int64_t sum[N * 4]{};
        for (It i = begin; i != end; ++i)
            for (int j = 0; j < N * 4; ++j)
                sum[j] += (*i)[j];
        for (int j = 0; j < N * 4; ++j)
            palette[start][j] = Byte((sum[j] + size / 2) / size);
        return node;
    }
    Book(Samples &samples, int offset, int capacity, std::istream *source) : palette(capacity), base(offset) {
        tree.reserve(2 * capacity);
        if (source) {
            check(source->read((char *)palette.data(), palette.size() * sizeof(Strip)).good(),
                  "invalid source dictionary");
            Samples used;
            for (const auto &strip : palette)
                if (strip[3] != 0)
                    used.push_back(strip.data());
            check(!used.empty(), "empty source dictionary");
            train(used.begin(), used.end(), 0, int(used.size()), true);
            return;
        }
        train(samples.begin(), samples.end(), 0, capacity);
    }
    int lookup(Pixels p) const {
        int i = 0;
        while (tree[i].left >= 0) {
            const auto &node = tree[i];
            i = p[node.feature] < node.split ? node.left : node.right;
        }
        int k = tree[i].index;
        int best = error(p, k);
        if (best > N * 3) {
            // Search the nearest neighbouring leaves to reduce contour chatter.
            int from = k & ~31;
            for (int j = from; j < std::min(from + 32, (int)palette.size()); ++j) {
                int e = error(p, j);
                if (e < best) {
                    best = e;
                    k = j;
                }
            }
        }
        return k;
    }
    int error(Pixels p, int id) const {
        const Strip &v = palette[id];
#if defined(_M_X64) || defined(__SSE2__)
        auto total = _mm_setzero_si128();
        for (int i = 0; i < N * 4; i += 16) {
            auto s = _mm_loadu_si128((const __m128i *)(p + i));
            auto t = _mm_loadu_si128((const __m128i *)(v.data() + i));
            auto a = _mm_sub_epi16(_mm_unpacklo_epi8(s, t), _mm_unpacklo_epi8(t, t));
            auto b = _mm_sub_epi16(_mm_unpackhi_epi8(s, t), _mm_unpackhi_epi8(t, t));
            total = _mm_add_epi32(total, _mm_add_epi32(_mm_madd_epi16(a, a), _mm_madd_epi16(b, b)));
        }
        total = _mm_add_epi32(total, _mm_srli_si128(total, 8));
        total = _mm_add_epi32(total, _mm_srli_si128(total, 4));
        return _mm_cvtsi128_si32(total);
#else
        int e = 0;
        for (int i = 0; i < N * 4; ++i) {
            int d = p[i] - v[i];
            e += d * d;
        }
        return e;
#endif
    }
    void save(std::ostream &out) const {
        out.write((const char *)palette.data(), palette.size() * N * 4);
    }
};

static void emit(std::vector<Byte> &data, unsigned id) {
    data.push_back(Byte(id));
    data.push_back(Byte(id >> 8));
}

int main(int argc, char **argv) {
    // In shared mode the caller already selected the timeline. Do not
    // generate a second set of frames for small screens.
    const bool shared = argc == 8 || argc == 9;
    check(argc == 4 || argc == 5 || shared,
          "usage: motion-pack input.rgba output.bin frames [width [wideMSE midMSE fineMSE [dictionary]]]");
    std::ifstream original;
    if (argc == 9)
        original.open(argv[8], std::ios::binary);
    std::istream *source = argc == 9 ? &original : nullptr;
    const int width = argc >= 5 ? std::atoi(argv[4]) : 1024;
    const int frames = std::atoi(argv[3]);
    check(width >= 64 && width <= 1024 && width % 64 == 0, "use a multiple of 64 up to 1024");
    check(frames > 0 && frames <= 288 && (shared || frames % 2 == 0), "invalid frame count");
    const int height = width * 9 / 16;
    const int pixels = width * height;
    std::ifstream in(argv[1], std::ios::binary);
    std::vector<Byte> raw(size_t(frames) * pixels * 4);
    check(in.read((char *)raw.data(), raw.size()).good() && in.peek() == EOF, "invalid RGBA size");
    std::ofstream out(argv[2], std::ios::binary);
    check(out.good(), "cannot open output");
    auto smooth = [](Pixels p, int width, int threshold) {
        int e = 0;
        for (int i = 1; i < width; ++i) {
            int dy = (p[i * 4 + 1] + p[i * 4 + 2]) - (p[i * 4 - 3] + p[i * 4 - 2]);
            e += dy * dy;
        }
        return e <= 4 * threshold * width;
    };
    Samples wide, medium, fine, samples;
    for (size_t i = 0; !source && i < raw.size(); i += 32 * 4 * 5)
        samples.push_back(raw.data() + i);
    for (auto p : samples)
        if (smooth(p, 32, 7))
            wide.push_back(p);
    Book<32> field(wide, 0, 8192, source);
    const int wideLimit = 32 * 3 * (shared ? std::atoi(argv[5]) : 4);
    const int midLimit = 8 * 3 * (shared ? std::atoi(argv[6]) : 9);
    const int fineLimit = 4 * 3 * (shared ? std::atoi(argv[7]) : 88);
    check(wideLimit > 0 && midLimit > 0 && fineLimit > 0, "invalid strip limits");
    for (auto p : samples) {
        if (field.error(p, field.lookup(p)) <= wideLimit)
            continue;
        for (int i = 0; i < 4; ++i)
            if (smooth(p + 32 * i, 8, 117))
                medium.push_back(p + 32 * i);
    }
    Book<8> shape(medium, 8192, 24576, source);
    for (auto base : samples) {
        if (field.error(base, field.lookup(base)) <= wideLimit)
            continue;
        for (int a = 0; a < 4; ++a) {
            Pixels p = base + a * 32;
            if (shape.error(p, shape.lookup(p)) <= midLimit)
                continue;
            fine.push_back(p);
            fine.push_back(p + 16);
        }
    }
    Book<4> edge(fine, 32768, 32767, source);
    check(!source || source->peek() == EOF, "source dictionary has trailing bytes");
    field.save(out);
    shape.save(out);
    edge.save(out);
    if (source)
        std::cerr << "Preserving source dictionary\n";
    else
        std::cerr << "Training strips " << wide.size() << " " << medium.size() << " " << fine.size() << "\n";
    double total = 0;
    int counts[4]{};
    auto encode = [&](Pixels frame, int length) {
        std::vector<Byte> data;
        for (int col = 0; col < length; col += 32) {
            Pixels p = frame + col * 4;
            int id = field.lookup(p), e = field.error(p, id);
            if (e <= wideLimit) {
                emit(data, field.base + id);
                total += e;
                counts[0]++;
                continue;
            }
            for (int i = 0; i < 4; ++i) {
                Pixels q = p + i * 32;
                id = shape.lookup(q);
                e = shape.error(q, id);
                if (e <= midLimit) {
                    emit(data, shape.base + id);
                    total += e;
                    counts[1]++;
                    continue;
                }
                for (int j = 0; j < 2; ++j) {
                    Pixels r = q + j * 16;
                    id = edge.lookup(r);
                    e = edge.error(r, id);
                    if (e > fineLimit) {
                        emit(data, 65535);
                        data.insert(data.end(), r, r + 16);
                        counts[3]++;
                    } else {
                        emit(data, edge.base + id);
                        total += e;
                        counts[2]++;
                    }
                }
            }
        }
        uint32_t len = (uint32_t)data.size();
        for (int i = 0; i < 4; ++i)
            out.put((char)(len >> (8 * i)));
        out.write((char *)data.data(), len);
    };
    for (int t = 0; t < frames; ++t)
        encode(raw.data() + t * pixels * 4, pixels);

    // The phone track uses the same palette. Filter before sampling so small
    // eyelashes, shards and title strokes survive display at table height.
    std::vector<Byte> phone(shared ? 0 : pixels);
    for (int t = 0; !shared && t < frames; t += 2) {
        Pixels source = raw.data() + t * pixels * 4;
        for (int j = 0; j < height / 2; ++j)
            for (int i = 0; i < width / 2; ++i) {
                Pixels p = source + (j * width + i) * 8;
                for (int k = 0; k < 4; ++k)
                    phone[(j * (width / 2) + i) * 4 + k] =
                        Byte((p[k] + p[k + 4] + p[k + width * 4] + p[k + width * 4 + 4] + 2) / 4);
            }
        encode(phone.data(), pixels / 4);
    }
    out.close();
    check(out.good(), "could not save all frames");
    std::cerr << "Strips/frame (32, 8, 4, literal): ";
    for (int n : counts)
        std::cerr << n / (shared ? frames : frames * 3 / 2) << " ";
    // Keep floating-point formatting out of the Windows iostream locale facet.
    if (total == 0)
        std::cerr << "\nPSNR lossless\n";
    else
        std::fprintf(stderr, "\nPSNR %.2f dB\n", 10 * log10(255. * 255 * 3 * pixels * frames * (shared ? 1.0 : 1.125) / total));
}

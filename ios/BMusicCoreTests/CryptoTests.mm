#import <XCTest/XCTest.h>

#import "TestSupport.h"

#include <core/crypto/crypto.hpp>

#include <array>
#include <cstdint>
#include <string>
#include <vector>

using namespace b_music_base_ncm;

namespace {
    std::vector<std::uint8_t> bytes(const std::string& text) {
        return {text.begin(), text.end()};
    }

    std::vector<std::uint8_t> unhex(const std::string& text) {
        auto decoded = crypto::hex_decode(text);
        return decoded ? decoded.value() : std::vector<std::uint8_t>{};
    }

    template <size_t N>
    std::string hex(const std::array<std::uint8_t, N>& data) {
        return crypto::hex_encode(std::span<const std::uint8_t>(data.data(), data.size()));
    }
}

@interface CryptoTests : XCTestCase
@end

@implementation CryptoTests

- (void)testMd5 {
    XCTAssertEqualStrings(crypto::md5_hex(std::string_view("")), "d41d8cd98f00b204e9800998ecf8427e");
    XCTAssertEqualStrings(crypto::md5_hex(std::string_view("abc")), "900150983cd24fb0d6963f7d28e17f72");
    XCTAssertEqualStrings(crypto::md5_hex(std::string_view("The quick brown fox jumps over the lazy dog"), true),
                   "9E107D9D372BB6826BD81D3542A419D6");
}

- (void)testSha256 {
    XCTAssertEqualStrings(hex(crypto::sha256_bytes(std::string_view("abc"))),
                   "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
    XCTAssertEqualStrings(hex(crypto::sha256_bytes(std::string_view(""))),
                   "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855");
}

- (void)testHmacSha256 {
    auto key = bytes("Jefe");
    auto data = bytes("what do ya want for nothing?");
    XCTAssertEqualStrings(hex(crypto::hmac_sha256(key, data)),
                   "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843");
}

- (void)testHkdfSha256 {
    auto ikm = unhex("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b");
    auto salt = unhex("000102030405060708090a0b0c");
    auto info = unhex("f0f1f2f3f4f5f6f7f8f9");
    auto okm = crypto::hkdf_sha256(ikm, salt, info, 42);
    XCTAssertEqualStrings(crypto::hex_encode(okm),
                   "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865");
}

- (void)testAesEcbFips197 {
    auto key = unhex("000102030405060708090a0b0c0d0e0f");
    auto plain = unhex("00112233445566778899aabbccddeeff");
    auto sealed = crypto::aes_ecb_encrypt(key, plain);
    XCTAssertTrue(sealed.has_value());
    std::vector<std::uint8_t> first(sealed->begin(), sealed->begin() + 16);
    XCTAssertEqualStrings(crypto::hex_encode(first), "69c4e0d86a7b0430d8cdb78070b4c55a");
    auto opened = crypto::aes_ecb_decrypt(key, *sealed);
    XCTAssertTrue(opened.has_value());
    XCTAssertTrue(*opened == plain);
}

- (void)testAesCbcRoundTrip {
    auto key = bytes("0CoJUm6Qyw8W8jud");
    auto iv = bytes("0102030405060708");
    auto plain = bytes("{\"ids\":\"[1,2,3]\",\"csrf_token\":\"\"}");
    auto sealed = crypto::aes_cbc_encrypt(key, iv, plain);
    XCTAssertTrue(sealed.has_value());
    XCTAssertEqual(sealed->size() % 16, 0u);
    auto opened = crypto::aes_cbc_decrypt(key, iv, *sealed);
    XCTAssertTrue(opened.has_value());
    XCTAssertTrue(*opened == plain);
}

- (void)testAesGcmNistVector {
    auto key = unhex("feffe9928665731c6d6a8f9467308308");
    auto iv = unhex("cafebabefacedbaddecaf888");
    auto plain = unhex("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525"
                       "b16aedf5aa0de657ba637b391aafd255");
    std::vector<std::uint8_t> aad;
    auto sealed = crypto::aes_gcm_encrypt(key, iv, aad, plain);
    XCTAssertTrue(sealed.has_value());
    XCTAssertEqualStrings(crypto::hex_encode(sealed->ciphertext),
                   "42831ec2217774244b7221b784d0d49ce3aa212f2c02a4e035c17e2329aca12e21d514b25466931c7d8f6a5aac84aa05"
                   "1ba30b396a0aac973d58e091473f5985");
    XCTAssertEqualStrings(hex(sealed->tag), "4d5c2af327cd64a62cf35abd2ba6fab4");
    auto opened = crypto::aes_gcm_decrypt(key, iv, aad, sealed->ciphertext, sealed->tag);
    XCTAssertTrue(opened.has_value());
    XCTAssertTrue(*opened == plain);
    auto tampered = sealed->tag;
    tampered[0] ^= 1;
    XCTAssertFalse(crypto::aes_gcm_decrypt(key, iv, aad, sealed->ciphertext, tampered).has_value());
}

- (void)testX25519Rfc7748 {
    auto alicePrivate = unhex("77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a");
    auto bobPublic = unhex("de9edb7d7b7dc1b4d35b61c2ece435373f8343c85b78674dadfc7e146f882b4f");
    std::array<std::uint8_t, 32> priv{};
    std::array<std::uint8_t, 32> pub{};
    std::copy(alicePrivate.begin(), alicePrivate.end(), priv.begin());
    std::copy(bobPublic.begin(), bobPublic.end(), pub.begin());
    XCTAssertEqualStrings(hex(crypto::x25519_public_from_private(priv)),
                   "8520f0098930a754748b7ddcb43ef75a0dbf3a0d26381af4eba4a98eaa9b4e6a");
    auto shared = crypto::x25519_shared_secret(priv, pub);
    XCTAssertTrue(shared.has_value());
    XCTAssertEqualStrings(hex(*shared), "4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742");
}

- (void)testEncodings {
    XCTAssertEqualStrings(crypto::base64_encode(std::string_view("B Music")), "QiBNdXNpYw==");
    auto decoded = crypto::base64_decode("QiBNdXNpYw==");
    XCTAssertTrue(decoded.has_value());
    XCTAssertEqualStrings(std::string(decoded->begin(), decoded->end()), "B Music");
    XCTAssertEqualStrings(crypto::url_encode("a b&c=中"), "a%20b%26c%3D%E4%B8%AD");
    XCTAssertEqualStrings(crypto::url_decode("a%20b%26c%3D%E4%B8%AD"), "a b&c=中");
    auto raw = bytes(std::string(4096, 'x') + "tail");
    auto packed = crypto::gzip_compress(raw);
    XCTAssertTrue(packed.has_value());
    XCTAssertTrue(crypto::is_gzip_compressed(*packed));
    XCTAssertLessThan(packed->size(), raw.size());
    auto unpacked = crypto::gzip_decompress(*packed);
    XCTAssertTrue(unpacked.has_value());
    XCTAssertTrue(*unpacked == raw);
}

- (void)testEapiParamsRoundTrip {
    std::string plain = "/api/song/lyric/v1-36cd479b6b5-{\"id\":1}-36cd479b6b5-0123456789abcdef";
    auto sealed = crypto::eapi_encrypt_params(plain);
    XCTAssertTrue(sealed.has_value());
    XCTAssertEqual(sealed->size() % 32, 0u);
    auto opened = crypto::eapi_decrypt_params(*sealed);
    XCTAssertTrue(opened.has_value());
    XCTAssertEqualStrings(*opened, plain);
}

- (void)testWeapiPayloadShape {
    auto payload = crypto::weapi_encrypt("{\"s\":\"周杰伦\"}");
    XCTAssertTrue(payload.has_value());
    XCTAssertFalse(payload->params.empty());
    XCTAssertEqual(payload->enc_sec_key.size(), 256u);
}

- (void)testRandomBytes {
    auto first = crypto::random_bytes(32);
    auto second = crypto::random_bytes(32);
    XCTAssertEqual(first.size(), 32u);
    XCTAssertTrue(first != second);
}

@end

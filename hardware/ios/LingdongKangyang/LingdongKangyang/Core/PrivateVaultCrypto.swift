import CryptoKit
import Foundation
import Security

/// 私库 L2 端到端加密（iOS 实现）—— 对齐 Android `PrivateVaultCrypto`。
///
/// <p>**2026-12-15 新增**：iOS 端此前**完全没有**保险库能力
/// （无 `vault`、无 `ciphertext`、无任何解密代码）。
/// Android 的实现是 AES/GCM/NoPadding + 128 位 tag，密钥存在 Android Keystore，
/// 服务端只收到密文与 nonce。</p>
///
/// <p>**iOS 对应方案**：<br>
/// - 算法：AES-GCM（与 Android 相同）<br>
/// - 密钥：256 位随机密钥，存在 **Keychain**（`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`，
///   不随 iCloud 同步、不随备份迁移）—— 对齐 Android「卸载即丢密钥、公司也无法恢复」的预期代价<br>
/// - 接口：base64(ciphertext) + base64(nonce)，与 Android / 后端字段名一致</p>
///
/// <p>**注意**：Android Keystore 与 iOS Keychain 是两套独立存储，
/// 因此在 Android 上加密的资料**不能在 iOS 上解密**。这是端到端加密的固有约束
/// （密钥不出设备），不是缺陷。跨端查看同一份私库需要各自在本地加密。</p>
enum PrivateVaultCrypto {

    /// 与 Android `PrivateVaultCrypto.ALIAS` 对齐的 Keychain 服务名。
    private static let service = "com.ldityun.kangyang.privatevault"
    private static let account = "lingdong_private_vault_v1"

    struct Payload {
        let ciphertext: String   // base64(密文 + tag)
        let nonce: String        // base64(12 字节 nonce)
    }

    enum VaultError: LocalizedError {
        case keyUnavailable
        case badBase64
        case decryptFailed

        var errorDescription: String? {
            switch self {
            case .keyUnavailable: return "本机加密密钥不可用"
            case .badBase64: return "密文格式不正确"
            case .decryptFailed: return "解密失败（密钥可能来自其它设备）"
            }
        }
    }

    // MARK: 密钥

    /// 取已有密钥，没有就生成一个 256 位随机密钥写入 Keychain。
    private static func key() throws -> SymmetricKey {
        if let data = readKey() {
            return SymmetricKey(data: data)
        }
        var bytes = [UInt8](repeating: 0, count: 32)
        let rc = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        guard rc == errSecSuccess else { throw VaultError.keyUnavailable }
        let data = Data(bytes)
        guard writeKey(data) else { throw VaultError.keyUnavailable }
        return SymmetricKey(data: data)
    }

    private static func readKey() -> Data? {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var out: AnyObject?
        let rc = SecItemCopyMatching(q as CFDictionary, &out)
        guard rc == errSecSuccess else { return nil }
        return out as? Data
    }

    private static func writeKey(_ data: Data) -> Bool {
        // 先删旧值，避免 duplicate item
        let del: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(del as CFDictionary)

        let add: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            // 只在设备解锁时可用；不随 iCloud Keychain 同步、不随备份迁移。
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    // MARK: 加解密

    /// 加密并返回 base64(nonce) + base64(密文‖tag)，字段名与 Android/后端一致。
    ///
    /// <p>**结构说明**：Android 的 `ciphertext` 是 `Cipher.doFinal()` 的输出，
    /// 其中**已包含 GCM tag**（Java 的 AES/GCM 输出 = 密文‖tag）。
    /// iOS 为保持后端字段兼容，`ciphertext` 也存「密文‖tag」，`nonce` 单独存。
    /// 这样解密时可以按 Java 的约定把最后 16 字节当 tag 拆出来。</p>
    static func encrypt(_ plaintext: Data) throws -> Payload {
        let box = try AES.GCM.seal(plaintext, using: try key())
        // combined = nonce(12) + ciphertext + tag(16)
        let combined = box.combined ?? Data()
        let nonceLen = 12
        let tagLen = 16
        guard combined.count > nonceLen + tagLen else { throw VaultError.decryptFailed }
        let nonce = combined.prefix(nonceLen)
        let body = combined.dropFirst(nonceLen).dropLast(tagLen)          // 纯密文
        let tag = combined.suffix(tagLen)                                  // tag
        var payload = Data(body)
        payload.append(tag)                                                // 密文‖tag
        return Payload(ciphertext: payload.base64EncodedString(),
                       nonce: Data(nonce).base64EncodedString())
    }

    /// 用 base64(密文‖tag) + base64(nonce) 解密（对齐 Java 的 GCM 输出格式）。
    static func decrypt(ciphertextB64: String, nonceB64: String) throws -> Data {
        guard let payload = Data(base64Encoded: ciphertextB64),
              let nonceData = Data(base64Encoded: nonceB64) else {
            throw VaultError.badBase64
        }
        let tagLen = 16
        guard payload.count > tagLen else { throw VaultError.badBase64 }
        let body = payload.dropLast(tagLen)
        let tag = payload.suffix(tagLen)
        do {
            let nonce = try AES.GCM.Nonce(data: nonceData)
            let box = try AES.GCM.SealedBox(nonce: nonce, ciphertext: body,
                                            tag: Data(tag))
            return try AES.GCM.open(box, using: try key())
        } catch {
            throw VaultError.decryptFailed
        }
    }
}

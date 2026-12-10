package com.lingdong.kangyang.voice;

import android.content.Context;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;

import java.security.KeyStore;

import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/**
 * L2 端到端加密：密钥只存在 Android Keystore，服务端只收到密文与 nonce。
 * 卸载 App/清除数据会丢失密钥，属于“公司也无法恢复”的预期代价。
 */
public final class PrivateVaultCrypto {
    public static final class Payload {
        public final String ciphertext;
        public final String nonce;

        Payload(String ciphertext, String nonce) {
            this.ciphertext = ciphertext;
            this.nonce = nonce;
        }
    }

    private static final String KEYSTORE = "AndroidKeyStore";
    private static final String ALIAS = "lingdong_private_vault_v1";
    private static final String TRANSFORMATION = "AES/GCM/NoPadding";
    private static final int TAG_BITS = 128;

    private PrivateVaultCrypto() { }

    public static Payload encrypt(Context context, byte[] plaintext) throws Exception {
        SecretKey key = getOrCreateKey();
        Cipher cipher = Cipher.getInstance(TRANSFORMATION);
        // Android Keystore 默认禁止调用方传 IV：由 Keystore 生成，再随密文保存。
        cipher.init(Cipher.ENCRYPT_MODE, key);
        byte[] nonce = cipher.getIV();
        byte[] encrypted = cipher.doFinal(plaintext);
        return new Payload(
                Base64.encodeToString(encrypted, Base64.NO_WRAP),
                Base64.encodeToString(nonce, Base64.NO_WRAP)
        );
    }

    public static byte[] decrypt(Context context, String ciphertextB64, String nonceB64) throws Exception {
        SecretKey key = getOrCreateKey();
        byte[] nonce = Base64.decode(nonceB64, Base64.NO_WRAP);
        byte[] encrypted = Base64.decode(ciphertextB64, Base64.NO_WRAP);
        Cipher cipher = Cipher.getInstance(TRANSFORMATION);
        cipher.init(Cipher.DECRYPT_MODE, key, new GCMParameterSpec(TAG_BITS, nonce));
        return cipher.doFinal(encrypted);
    }

    private static SecretKey getOrCreateKey() throws Exception {
        KeyStore keyStore = KeyStore.getInstance(KEYSTORE);
        keyStore.load(null);
        if (!keyStore.containsAlias(ALIAS)) {
            KeyGenerator generator = KeyGenerator.getInstance(
                    KeyProperties.KEY_ALGORITHM_AES, KEYSTORE);
            generator.init(new KeyGenParameterSpec.Builder(
                    ALIAS, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(256)
                    .build());
            generator.generateKey();
        }
        return (SecretKey) keyStore.getKey(ALIAS, null);
    }
}

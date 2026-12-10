/**
 * 头像上传（真实后端路径）
 * POST /api/v1/records/members/{member_id}/avatar
 * multipart/form-data，字段 `file`（png/jpg/jpeg/webp，≤5MB）→ 返回 member 数据（含 avatar_url）。
 * 裁剪由 UI 层完成（PhotoViewPicker + PixelMap），本服务只负责把文件上传。
 */
import { http } from '@kit.NetworkKit';
import { fileIo } from '@kit.CoreFileKit';
import { BASE_URL } from './Api';

export interface AvatarUploadResult {
  avatar_url?: string;
}

interface MemberAvatarData {
  avatar_url?: string;
  member?: MemberAvatarData;
}

interface MemberAvatarEnvelope {
  Data?: MemberAvatarData;
  data?: MemberAvatarData;
}

export class AvatarApi {
  /** 上传已裁剪好的头像文件；返回 avatar_url（可能为空，调用方应刷新 member 后读取）。 */
  static async upload(token: string, memberId: string, filePath: string): Promise<AvatarUploadResult> {
    if (memberId.length === 0) {
      throw new Error('未选择成员');
    }
    if (filePath.length === 0) {
      throw new Error('未选择图片');
    }
    const stat = fileIo.statSync(filePath);
    if (stat.size <= 0) {
      throw new Error('图片文件为空');
    }
    if (stat.size > 5 * 1024 * 1024) {
      throw new Error('图片超过 5MB，请先裁剪压缩');
    }
    const file = fileIo.openSync(filePath, fileIo.OpenMode.READ_ONLY);
    let buffer: ArrayBuffer;
    try {
      buffer = new ArrayBuffer(stat.size);
      fileIo.readSync(file.fd, buffer);
    } finally {
      fileIo.closeSync(file);
    }
    const lower = filePath.toLowerCase();
    let contentType = 'image/jpeg';
    if (lower.endsWith('.png')) {
      contentType = 'image/png';
    } else if (lower.endsWith('.webp')) {
      contentType = 'image/webp';
    }
    const request = http.createHttp();
    try {
      const headers: Record<string, string> = {};
      if (token.length > 0) {
        headers['Authorization'] = `Bearer ${token}`;
      }
      const response = await request.request(
        BASE_URL + `/api/v1/records/members/${memberId}/avatar`,
        {
          method: http.RequestMethod.POST,
          header: headers,
          multiFormDataList: [
            {
              name: 'file',
              contentType: contentType,
              remoteFileName: lower.endsWith('.png') ? 'avatar.png' :
                (lower.endsWith('.webp') ? 'avatar.webp' : 'avatar.jpg'),
              data: buffer
            }
          ],
          expectDataType: http.HttpDataType.STRING,
          connectTimeout: 20000,
          readTimeout: 60000
        });
      const text = response.result as string;
      if (response.responseCode < 200 || response.responseCode >= 300) {
        throw new Error(`HTTP ${response.responseCode}: ${text}`);
      }
      const envelope = JSON.parse(text) as MemberAvatarEnvelope;
      const data = envelope.Data ?? envelope.data;
      const result: AvatarUploadResult = {
        avatar_url: data?.avatar_url ?? data?.member?.avatar_url ?? ''
      };
      return result;
    } finally {
      request.destroy();
    }
  }
}

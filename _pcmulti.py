import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\components\DocumentsPanel.tsx'
s = io.open(p, encoding='utf-8').read()

s = s.replace(
    "  const [selectedFile, setSelectedFile] = useState<File | null>(null);",
    "  const [selectedFiles, setSelectedFiles] = useState<File[]>([]);",
    1,
)

old_pick = '''  const pickFile = (file: File | null) => {
    setUploadError('');
    if (!file) {
      setSelectedFile(null);
      return;
    }
    if (file.size > 20 * 1024 * 1024) {
      setUploadError('文件超过 20MB，请压缩或拆分为更小的文件');
      setSelectedFile(null);
      return;
    }
    setSelectedFile(file);
    if (!title.trim()) {
      const baseName = file.name.replace(/\\.[^.]+$/, '');
      setTitle(baseName || '康养文档');
    }
  };'''
new_pick = '''  const pickFiles = (files: FileList | null) => {
    setUploadError('');
    if (!files || files.length === 0) {
      setSelectedFiles([]);
      return;
    }
    const list = Array.from(files);
    const tooLarge = list.find((file) => file.size > 20 * 1024 * 1024);
    if (tooLarge) {
      setUploadError(`文件「${tooLarge.name}」超过 20MB，请压缩或拆分`);
      setSelectedFiles([]);
      return;
    }
    setSelectedFiles(list);
    if (!title.trim() && list.length === 1) {
      const baseName = list[0].name.replace(/\\.[^.]+$/, '');
      setTitle(baseName || '康养文档');
    }
  };'''
assert old_pick in s
s = s.replace(old_pick, new_pick, 1)

old_upload = '''  const upload = async () => {
    if (!selectedFile) {
      setUploadError('请选择要上传的文件');
      return;
    }
    setUploading(true);
    setUploadError('');
    setProgress(0);
    try {
      const created = await recordsApi.uploadDocument(
        memberId,
        { file: selectedFile, doc_type: docType, title: title.trim() || undefined },
        (percent) => setProgress(percent),
      );
      push(`文档「${created?.title || selectedFile.name}」已上传，正在后台解析`, 'success');
      setSelectedFile(null);
      setTitle('');
      setProgress(0);
      if (fileInputRef.current) fileInputRef.current.value = '';
      await onRefresh();
    } catch (error) {
      const message = friendlyDocumentError(toRecordsError(error).message);
      setUploadError(message);
      push(message, 'error');
    } finally {
      setUploading(false);
    }
  };'''
new_upload = '''  const upload = async () => {
    if (selectedFiles.length === 0) {
      setUploadError('请选择要上传的文件');
      return;
    }
    setUploading(true);
    setUploadError('');
    setProgress(0);
    let uploaded = 0;
    let failed = 0;
    try {
      for (let index = 0; index < selectedFiles.length; index += 1) {
        const file = selectedFiles[index];
        try {
          const created = await recordsApi.uploadDocument(
            memberId,
            {
              file,
              doc_type: docType,
              title: (selectedFiles.length === 1 ? title.trim() : '') || undefined,
            },
            (percent) => setProgress(Math.round(((index + percent / 100) / selectedFiles.length) * 100)),
          );
          push(`文档「${created?.title || file.name}」已上传，正在后台解析`, 'success');
          uploaded += 1;
        } catch (error) {
          failed += 1;
          push(`文档「${file.name}」上传失败：${friendlyDocumentError(toRecordsError(error).message)}`, 'error');
        }
      }
      setSelectedFiles([]);
      setTitle('');
      setProgress(100);
      if (fileInputRef.current) fileInputRef.current.value = '';
      await onRefresh();
      if (uploaded > 0) {
        push(`批量上传完成：成功 ${uploaded} 个${failed ? `，失败 ${failed} 个` : ''}`, failed ? 'error' : 'success');
      }
    } finally {
      setUploading(false);
    }
  };'''
assert old_upload in s
s = s.replace(old_upload, new_upload, 1)

s = s.replace(
    '''                  onChange={(event) => pickFile(event.target.files?.[0] || null)}''',
    '''                  multiple
                  onChange={(event) => pickFiles(event.target.files)}''',
    1,
)
s = s.replace(
    '''                  {selectedFile
                    ? `${selectedFile.name}（${formatFileSize(selectedFile.size)}）`
                    : '未选择文件'}''',
    '''                  {selectedFiles.length > 0
                    ? selectedFiles.length === 1
                      ? `${selectedFiles[0].name}（${formatFileSize(selectedFiles[0].size)}）`
                      : `已选择 ${selectedFiles.length} 个文件`
                    : '未选择文件（可多选）'}''',
    1,
)
s = s.replace(
    "            disabled={!selectedFile}",
    "            disabled={selectedFiles.length === 0}",
    1,
)
s = s.replace(
    "            上传并解析",
    "            {selectedFiles.length > 1 ? `上传 ${selectedFiles.length} 份并解析` : '上传并解析'}",
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('pc multi select')

import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\CareFragment.java'
s = io.open(p, encoding='utf-8').read()

s = s.replace(
    "        view.findViewById(R.id.btnUploadCareDoc).setOnClickListener(v -> documentPicker.launch(\"*/*\"));",
    "        view.findViewById(R.id.btnUploadCareDoc).setOnClickListener(v -> {\n            try {\n                documentPicker.launch(\"*/*\");\n            } catch (Exception e) {\n                Toast.makeText(requireContext(), \"无法打开文件选择器\", Toast.LENGTH_SHORT).show();\n            }\n        });",
    1,
)

s = s.replace(
    "    private void onDocumentPicked(Uri uri) {\n        if (uri == null || careMemberId.isEmpty()) {",
    "    private void onDocumentPicked(Uri uri) {\n        if (!isAdded() || getContext() == null) return;\n        if (uri == null || careMemberId.isEmpty()) {",
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('care defensive')

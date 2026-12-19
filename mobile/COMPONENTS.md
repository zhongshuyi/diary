# Flutter 组件索引

本表覆盖 `mobile/lib`。项目内的导入路径在表中省略了 `package:diary/` 前缀，例如 `import 'package:diary/pages/chat/chat_page.dart';`。示例路径也相对于 `mobile/lib`。可按名称或用途搜索。

## 对话与日记

| 组件与用途 | 导入路径 | 状态 | 调用示例 |
| --- | --- | --- | --- |
| `ChatPage` 对话列表、发送、心情选择 | `pages/chat/chat_page.dart` | 已接入 | `app/mobile_diary_shell.dart` |
| `_ChatMoodEvent` 独立心情、`_ChatMoodBadge` 附带心情 | 随 `ChatPage` 使用 | 对话页私有 | `pages/chat/chat_page.dart` 中的 `_ChatEntryBubbleState` |
| `DiaryChatAppearance`、`DiaryChatParticipantAvatar`、`DiaryChatAppearancePreview` 对话样式、头像和预览 | `widgets/diary_chat_appearance.dart` | 已接入 | `pages/settings/chat_appearance_settings_page.dart` |
| `DiaryChatBackgroundLayer` 聊天背景 | `widgets/diary_chat_background.dart` | 已接入 | `pages/chat/chat_page.dart` |
| `LocalAssistantReply` 日记陪伴回复 | `widgets/local_assistant_reply.dart` | 已接入 | `pages/entry/entry_detail_page.dart` |
| `ChatTranscriptBubble` 对话中的转写结果 | `pages/chat/chat_transcript_bubble.dart` | 对话模块已接入 | `pages/chat/chat_page.dart` |
| `QuickCaptureSheet` 带附件的速记面板 | `pages/entry/quick_capture_sheet.dart` | 已接入 | `app/mobile_diary_shell.dart` |
| `showQuickCaptureSheet` 文本速记弹层 | `widgets/quick_capture_sheet.dart` | 已接入 | `widgets/draggable_quick_capture.dart` |
| `DraggableQuickCaptureFab` 悬浮速记入口 | `widgets/draggable_quick_capture.dart` | 已接入 | `app/mobile_diary_shell.dart` |
| `DayEntryCard` 按日展示记录 | `widgets/day_entry_card.dart` | 已接入 | `pages/home/home_page.dart` |
| `DiaryEntryCard` 日记摘要 | `widgets/entry_card.dart` | 已接入 | `pages/favorites/favorites_page.dart` |
| `DiaryRichTextViewer` 富文本只读展示 | `widgets/rich_text_viewer.dart` | 已接入 | `pages/chat/chat_page.dart` |
| `TrashFeedbackToast` 移入回收站反馈 | `widgets/trash_feedback_toast.dart` | 已接入 | `app/diary_shell.dart` |

## 录音与媒体

| 组件与用途 | 导入路径 | 状态 | 调用示例 |
| --- | --- | --- | --- |
| `HoldToRecordButton` 按住录音 | `widgets/hold_to_record_button.dart` | 已接入 | `pages/entry/entry_editor_page.dart` |
| `RecordingFeedback` 录音浮层 | `widgets/recording_feedback.dart` | 已接入 | `widgets/hold_to_record_button.dart` |
| `DiaryAudioPlayer` 语音播放与波形 | `widgets/diary_audio_player.dart` | 已接入 | `pages/chat/chat_page.dart` |
| `AudioTranscript` 详情页转写操作 | `widgets/audio_transcript.dart` | 已接入 | `pages/entry/entry_detail_page.dart` |
| `pickDiaryPhotos` 应用内选图 | `widgets/in_app_photo_picker.dart` | 已接入 | `pages/entry/quick_capture_sheet.dart` |
| `SelectedPhotoStrip` 已选照片条 | `widgets/selected_photo_strip.dart` | 已接入 | `pages/entry/entry_editor_page.dart` |
| `DiaryImageThumbnail`、`showDiaryImageViewer` 缩略图和大图浏览 | `widgets/diary_image_viewer.dart` | 已接入 | `pages/chat/chat_page.dart`、`pages/media/media_page.dart` |
| `DiaryVideoPreview` 视频预览 | `widgets/diary_video_player.dart` | 已接入 | `pages/media/media_page.dart` |
| `LocalMediaPreview` 本地媒体预览 | `widgets/local_media_preview.dart` | 已接入，按平台导出 | `pages/media/media_page.dart` |

## 导航、设置与基础控件

| 组件与用途 | 导入路径 | 状态 | 调用示例 |
| --- | --- | --- | --- |
| `DiaryBottomNavigation` 底部导航 | `widgets/diary_navigation.dart` | 已接入 | `app/mobile_diary_shell.dart` |
| `DiaryPageIntro` 页面介绍 | `widgets/page_intro.dart` | 已接入 | `pages/profile/profile_page.dart` |
| `DiaryAvatar` 个人头像 | `widgets/diary_avatar.dart` | 已接入 | `pages/profile/profile_page.dart` |
| `DiaryUserAvatar` 独立用户头像 | `widgets/diary_user_avatar.dart` | 可按需使用，当前无调用 | `const DiaryUserAvatar(size: 40)` |
| `cropDiaryAvatar` 头像裁剪 | `widgets/avatar_cropper.dart` | 已接入 | `app/diary_shell.dart` |
| `SettingsCard`、`SettingsFeatureSwitch`、`SettingsHelp` 设置卡片、开关和说明 | `pages/settings/settings_controls.dart` | 设置模块已接入 | `pages/settings/transcription_settings_page.dart` |
| `AppLockSettings` 应用锁设置 | `widgets/app_lock_settings.dart` | 已接入 | `pages/settings/settings_page.dart` |
| `AppPinPad` 密码键盘 | `widgets/app_pin_pad.dart` | 已接入 | `app/diary_lock_gate.dart` |
| `TextField`、`IconButton`、`showModalBottomSheet` 输入、按钮和弹层 | `package:flutter/material.dart` | 已接入 | `pages/chat/chat_page.dart` |
| `CalendarDatePicker2` 日期选择 | `package:calendar_date_picker2/calendar_date_picker2.dart` | 已接入 | `pages/calendar/calendar_page.dart` |
| `QuillEditor.basic` 富文本编辑 | `package:flutter_quill/flutter_quill.dart` | 已接入 | `pages/entry/entry_editor_page.dart` |

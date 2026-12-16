import { assertEquals, assertNotEquals } from 'https://deno.land/std@0.224.0/assert/mod.ts';
import { parseModelJson, validateChanges } from './extraction.ts';

const sample = (type: string, subject: string, original_date: string | null, new_date: string | null, room = '', confidence = 0.9) => ({
  changes: [{ type, subject, original_date, new_date, slot: 'Tiết 2-4', room, reason: 'Thông báo điều chỉnh lịch học', confidence }],
});

Deno.test('email mẫu: thông báo nghỉ học được trích xuất', () => {
  const result = validateChanges(sample('cancel', 'Phân tích dữ liệu', '2026-12-17', null));
  assertNotEquals(result, null);
  assertEquals(result?.[0].type, 'cancel');
});

Deno.test('email mẫu: thông báo học bù được trích xuất', () => {
  const result = validateChanges(sample('makeup', 'Cơ sở dữ liệu', '2026-12-17', '2026-12-20'));
  assertEquals(result?.[0].new_date, '2026-12-20');
});

Deno.test('email mẫu: thông báo đổi phòng được trích xuất', () => {
  const result = validateChanges(sample('room_change', 'Mạng máy tính', '2026-12-18', '2026-12-18', 'V.A301'));
  assertEquals(result?.[0].room, 'V.A301');
});

Deno.test('email mẫu: email không liên quan cho kết quả rỗng', () => {
  assertEquals(validateChanges({ changes: [] }), []);
});

Deno.test('email mẫu: nội dung mơ hồ confidence thấp bị loại', () => {
  assertEquals(validateChanges(sample('other', 'Có thể đổi tiết', null, null, '', 0.45)), []);
});

Deno.test('validator từ chối JSON sai schema hoặc có trường thừa', () => {
  assertEquals(validateChanges({ changes: [{ type: 'cancel', confidence: 1 }] }), null);
  assertEquals(validateChanges({ changes: [], extra: true }), null);
  assertEquals(parseModelJson('{malformed'), null);
});

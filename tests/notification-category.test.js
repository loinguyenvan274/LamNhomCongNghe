/**
 * TEST BỘ PHÂN LOẠI 6 LOẠI THÔNG BÁO CHÍNH (Pure Unit Tests + Direct PostgreSQL Tests)
 */

const test = require('node:test');
const assert = require('node:assert/strict');
const { Readable } = require('node:stream');
const {
  detectNotificationCategory,
  classifyNotification,
} = require('../src/services/classifier.service');
const { createServer } = require('../src/server');
const { notificationRouter } = require('../src/api/notification.routes');
const {
  createTestPool,
  resetDatabase,
  seedStudent,
  teardownTestPool,
} = require('./helpers/pg-test-harness');

async function callApi(controller, { method = 'GET', url = '/', body = null } = {}) {
  const payloadStr = body ? JSON.stringify(body) : '';
  const req = Readable.from(payloadStr ? [Buffer.from(payloadStr)] : []);
  req.method = method;
  req.url = url;
  req.headers = { host: 'localhost:3000', 'content-type': 'application/json' };

  let statusCode = 200;
  let rawResponse = '';

  const res = {
    writeHead(code) {
      statusCode = code;
    },
    end(chunk = '') {
      rawResponse += chunk;
    },
  };

  await notificationRouter(req, res, controller);
  return {
    status: statusCode,
    json: rawResponse ? JSON.parse(rawResponse) : null,
  };
}

test('1. Phân loại chuẩn xác: Thông báo học tập (ACADEMIC)', () => {
  const r1 = detectNotificationCategory({
    title: 'Thông báo thay đổi lịch học và đổi phòng học môn Công nghệ phần mềm',
    content: 'Do giảng viên đi công tác, lớp IT401 chuyển sang học bù phòng F302.',
  });
  assert.equal(r1.category, 'ACADEMIC');
  assert.equal(r1.category_code, 'hoc_tap');
  assert.equal(r1.category_name, 'Thông báo học tập');
  assert.equal(r1.category_tag, '#HọcTập');

  const r2 = detectNotificationCategory({
    title: 'Nghỉ học tiết 1-3 và sắp xếp lịch học bù vào sáng thứ Bảy',
    content: 'Sinh viên theo dõi thời khóa biểu điều chỉnh trên hệ thống.',
  });
  assert.equal(r2.category, 'ACADEMIC');

  const r3 = classifyNotification({
    title: 'Lịch thi kết thúc học phần môn Mạng máy tính học kỳ 1',
    content: 'Danh sách phòng thi và ca thi đã được cập nhật.',
  });
  assert.equal(r3.category, 'ACADEMIC');
  assert.ok(r3.tags.includes('#HọcTập'));
});

test('2. Phân loại chuẩn xác: Thông báo điểm số (GRADE)', () => {
  const r1 = detectNotificationCategory({
    title: 'Thông báo tiếp nhận đơn phúc khảo điểm thi kết thúc học phần học kỳ 1',
    content: 'Sinh viên có nguyện vọng phúc khảo nộp đơn trực tuyến trước ngày 25.',
  });
  assert.equal(r1.category, 'GRADE');
  assert.equal(r1.category_code, 'diem_so');
  assert.equal(r1.category_name, 'Thông báo điểm số');
  assert.equal(r1.category_tag, '#ĐiểmSố');

  const r2 = detectNotificationCategory({
    title: 'Danh sách sinh viên bị cảnh báo kết quả học tập và cảnh báo học vụ đợt 1',
    content: 'Các sinh viên có điểm GPA dưới ngưỡng cần đến phòng đào tạo để tư vấn học vụ.',
  });
  assert.equal(r2.category, 'GRADE');

  const r3 = classifyNotification({
    title: 'Công bố bảng điểm tổng kết và thời hạn khiếu nại điểm môn CSDL',
    content: 'Giảng viên đã nhập điểm số lên trang cá nhân sinh viên.',
  });
  assert.equal(r3.category, 'GRADE');
  assert.ok(r3.tags.includes('#ĐiểmSố'));
});

test('3. Phân loại chuẩn xác: Thông báo hành chính (ADMINISTRATIVE)', () => {
  const r1 = detectNotificationCategory({
    title: 'Kế hoạch đăng ký học phần tín chỉ cho học kỳ tiếp theo năm học 2026-2027',
    content: 'Hệ thống mở cổng đăng ký theo từng khóa từ 8h00 ngày 15/12.',
  });
  assert.equal(r1.category, 'ADMINISTRATIVE');
  assert.equal(r1.category_code, 'hanh_chinh');
  assert.equal(r1.category_name, 'Thông báo hành chính');
  assert.equal(r1.category_tag, '#HànhChính');

  const r2 = detectNotificationCategory({
    title: 'Thông báo gia hạn nộp học phí và thời hạn thanh toán học phí qua ngân hàng',
    content: 'Nhà trường gia hạn thời gian đóng học phí đến hết ngày 30.',
  });
  assert.equal(r2.category, 'ADMINISTRATIVE');

  const r3 = classifyNotification({
    title: 'Hướng dẫn rút học phần và nộp hồ sơ xin miễn giảm học phí',
    content: 'Sinh viên làm theo quy định thủ tục hành chính tại phòng một cửa.',
  });
  assert.equal(r3.category, 'ADMINISTRATIVE');
  assert.ok(r3.tags.includes('#HànhChính'));
});

test('4. Phân loại chuẩn xác: Hoạt động sự kiện (EVENT)', () => {
  const r1 = detectNotificationCategory({
    title: 'Mời sinh viên tham dự Workshop Trí tuệ nhân tạo và Cuộc thi Hackathon 2026',
    content: 'Chương trình diễn ra tại hội trường F với nhiều phần quà giá trị.',
  });
  assert.equal(r1.category, 'EVENT');
  assert.equal(r1.category_code, 'su_kien');
  assert.equal(r1.category_name, 'Hoạt động sự kiện');
  assert.equal(r1.category_tag, '#HoạtĐộngSựKiện');

  const r2 = detectNotificationCategory({
    title: 'Chiến dịch hoạt động tình nguyện Mùa hè xanh và ngày hội hiến máu nhân đạo',
    content: 'Đoàn Thanh niên phát động phong trào hiến máu cứu người.',
  });
  assert.equal(r2.category, 'EVENT');

  const r3 = classifyNotification({
    title: 'Đêm nhạc giao lưu chào tân sinh viên và giải bóng đá truyền thống câu lạc bộ',
    content: 'Mời toàn thể sinh viên các khóa tham gia cổ vũ phong trào.',
  });
  assert.equal(r3.category, 'EVENT');
  assert.ok(r3.tags.includes('#HoạtĐộngSựKiện'));
});

test('5. Phân loại chuẩn xác: Thông báo nghề nghiệp (CAREER)', () => {
  const r1 = detectNotificationCategory({
    title: 'Thông báo tuyển dụng thực tập sinh và cơ hội việc làm tại tập đoàn FPT',
    content: 'Tuyển các vị trí thực tập Lập trình viên Flutter, Backend Node.js.',
  });
  assert.equal(r1.category, 'CAREER');
  assert.equal(r1.category_code, 'nghe_nghiep');
  assert.equal(r1.category_name, 'Thông báo nghề nghiệp');
  assert.equal(r1.category_tag, '#NghềNghiệp');

  const r2 = detectNotificationCategory({
    title: 'Thông báo hạn ứng tuyển thực tập tốt nghiệp và nộp hồ sơ CV đợt hè',
    content: 'Hạn cuối nhận hồ sơ ứng tuyển thực tập doanh nghiệp là trước ngày 10/05.',
  });
  assert.equal(r2.category, 'CAREER');

  const r3 = classifyNotification({
    title: 'Ngày hội việc làm Job Fair 2026 dành cho sinh viên sắp tốt nghiệp',
    content: 'Hơn 50 doanh nghiệp tham gia tuyển sinh viên với hàng trăm vị trí việc làm hấp dẫn.',
  });
  assert.equal(r3.category, 'CAREER');
  assert.ok(r3.tags.includes('#NghềNghiệp'));
});

test('6. Phân loại chuẩn xác: Học bổng (SCHOLARSHIP)', () => {
  const r1 = detectNotificationCategory({
    title: 'Thông báo xét cấp học bổng khuyến khích học tập học kỳ 1 năm học 2026-2027',
    content: 'Sinh viên đủ điều kiện nộp hồ sơ học bổng tại phòng Công tác Sinh viên.',
  });
  assert.equal(r1.category, 'SCHOLARSHIP');
  assert.equal(r1.category_code, 'hoc_bong');
  assert.equal(r1.category_name, 'Học bổng');
  assert.equal(r1.category_tag, '#HọcBổng');

  const r2 = classifyNotification({
    title: 'Doanh nghiệp trao học bổng tài trợ cho sinh viên vượt khó học giỏi',
    content: 'Quỹ học bổng doanh nghiệp thông báo danh sách nhận học bổng đợt 2.',
  });
  assert.equal(r2.category, 'SCHOLARSHIP');
  assert.ok(r2.tags.includes('#HọcBổng'));
});

test('7. REST API: GET /api/v1/notifications/categories trả về đủ 6 loại thông báo', async () => {
  const { controller } = createServer();
  const res = await callApi(controller, {
    method: 'GET',
    url: '/api/v1/notifications/categories',
  });

  assert.equal(res.status, 200);
  assert.equal(res.json.status, 'success');
  const cats = res.json.data;
  assert.equal(cats.length, 6);

  const codes = cats.map((c) => c.category);
  assert.deepEqual(
    codes.sort(),
    ['ACADEMIC', 'ADMINISTRATIVE', 'CAREER', 'EVENT', 'GRADE', 'SCHOLARSHIP'].sort()
  );

  const scholarship = cats.find((c) => c.category === 'SCHOLARSHIP');
  assert.equal(scholarship.category_name, 'Học bổng');
  assert.equal(scholarship.category_tag, '#HọcBổng');
});

test('7b. REST API: POST /api/v1/notifications/classify trả về trường category', async () => {
  const { controller } = createServer();
  const res = await callApi(controller, {
    method: 'POST',
    url: '/api/v1/notifications/classify',
    body: {
      title: 'Thông báo tuyển dụng thực tập sinh và hạn ứng tuyển thực tập kỳ hè',
      content: 'Công ty công nghệ tuyển sinh viên thực tập có phụ cấp.',
    },
  });

  assert.equal(res.status, 200);
  assert.equal(res.json.data.category, 'CAREER');
  assert.equal(res.json.data.category_name, 'Thông báo nghề nghiệp');
  assert.ok(res.json.data.tags.includes('#NghềNghiệp'));
});

test.describe('Notification Categories Direct PostgreSQL Tests', () => {
  let pool;

  test.before(async () => {
    pool = await createTestPool();
  });

  test.beforeEach(async () => {
    await resetDatabase(pool);
    await seedStudent(pool, { student_code: '102200001' });
  });

  test.after(async () => {
    await teardownTestPool(pool);
  });

  test('8. Lọc đa lựa chọn (Multi-select): Chọn Học bổng + Điểm số kết hợp nguồn Phòng CTSV / Tất cả', async () => {
    const { controller, services } = createServer(pool);
    const { notificationSvc, deadlineSvc } = services;

    await notificationSvc.ingestNotification({
      title: 'Thông báo xét học bổng khuyến khích học tập Phòng CTSV đợt 1',
      content: 'Sinh viên nộp hồ sơ học bổng trước ngày 25/12/2026.',
      source_channel: 'DUT_STUDENT_AFFAIRS',
    });
    await notificationSvc.ingestNotification({
      title: 'Phúc khảo điểm và cảnh báo kết quả học tập học kỳ 1',
      content: 'Phòng CTSV tiếp nhận đơn phúc khảo điểm trước ngày 28/12/2026.',
      source_channel: 'DUT_STUDENT_AFFAIRS',
    });
    await notificationSvc.ingestNotification({
      title: 'Hoạt động tình nguyện Mùa hè xanh Phòng CTSV',
      content: 'Đăng ký tham gia chiến dịch tình nguyện.',
      source_channel: 'DUT_STUDENT_AFFAIRS',
    });

    const filteredFeed = await notificationSvc.getFeedNotifications({
      source_channel: 'DUT_STUDENT_AFFAIRS',
      categories: 'SCHOLARSHIP,GRADE',
    });
    assert.ok(filteredFeed.notifications.length >= 2);
    assert.ok(
      filteredFeed.notifications.every(
        (n) =>
          (n.source_channel === 'DUT_STUDENT_AFFAIRS' || n.source_type === 'DUT_STUDENT_AFFAIRS') &&
          ['SCHOLARSHIP', 'GRADE'].includes(n.category)
      )
    );

    const putRes = await callApi(controller, {
      method: 'PUT',
      url: '/api/v1/students/preferences',
      body: {
        student_code: '102200001',
        is_personalized_enabled: true,
        interested_topics: ['SCHOLARSHIP', 'GRADE'],
      },
    });
    assert.equal(putRes.status, 200);

    const personalizedFeed = await notificationSvc.getFeedNotifications({
      student_id: '102200001',
    });
    assert.ok(
      personalizedFeed.notifications.every(
        (n) => n.is_emergency || ['SCHOLARSHIP', 'GRADE'].includes(n.category)
      )
    );

    const personalizedDeadlines = await deadlineSvc.getDeadlines('102200001');
    assert.ok(
      personalizedDeadlines.every((d) => ['SCHOLARSHIP', 'GRADE'].includes(d.category))
    );
  });

  test('8b. REST API & Ingest: Lưu thông báo có phân loại category và lọc theo category', async () => {
    const { services } = createServer(pool);
    const { notificationSvc } = services;

    const ingGrade = await notificationSvc.ingestNotification({
      title: 'Thông báo kết quả phúc khảo điểm thi học kỳ môn Công nghệ phần mềm',
      content: 'Điểm số chính thức của các sinh viên phúc khảo đã được cập nhật.',
      source_channel: 'DUT_TESTING_QA',
    });
    assert.equal(ingGrade.notification.category, 'GRADE');

    const ingCareer = await notificationSvc.ingestNotification({
      title: 'Cơ hội thực tập và tuyển dụng kỹ sư phần mềm tại Đà Nẵng',
      content: 'Doanh nghiệp tuyển dụng sinh viên tốt nghiệp loại khá giỏi.',
      source_channel: 'DUT_STUDENT_AFFAIRS',
    });
    assert.equal(ingCareer.notification.category, 'CAREER');

    const feedGrade = await notificationSvc.getFeedNotifications({ category: 'GRADE' });
    assert.ok(feedGrade.notifications.some((n) => n.id === ingGrade.notification.id));
    assert.ok(feedGrade.notifications.every((n) => n.category === 'GRADE' || n.category_code === 'diem_so'));

    const feedCareer = await notificationSvc.getFeedNotifications({ category: 'CAREER' });
    assert.ok(feedCareer.notifications.some((n) => n.id === ingCareer.notification.id));
    assert.ok(feedCareer.notifications.every((n) => n.category === 'CAREER' || n.category_code === 'nghe_nghiep'));
  });

  test('9. Phân trang, lọc trạng thái đọc (UNREAD/READ) và Đánh dấu tất cả đã đọc (read-all)', async () => {
    const { controller, services } = createServer(pool);
    const { notificationSvc } = services;
    await seedStudent(pool, { student_code: '102230099' });

    const created = [];
    for (let i = 1; i <= 5; i++) {
      const res = await notificationSvc.ingestNotification({
        title: `Thông báo phân trang thử nghiệm số ${i}`,
        content: `Nội dung thông báo số ${i}`,
        source_channel: 'DUT_GENERAL',
        published_at: new Date(Date.now() - i * 60000).toISOString(),
      });
      created.push(res.notification);
    }

    const page1 = await controller.listNotifications({ student_id: '102230099', page: '1', limit: '2' });
    assert.equal(page1.statusCode, 200);
    assert.equal(page1.body.data.notifications.length, 2);
    assert.equal(page1.body.data.pagination.page, 1);
    assert.equal(page1.body.data.pagination.has_more, true);

    const page2 = await controller.listNotifications({ student_id: '102230099', page: '2', limit: '2' });
    assert.equal(page2.body.data.notifications.length, 2);
    assert.equal(page2.body.data.pagination.page, 2);
    assert.notEqual(page1.body.data.notifications[0].id, page2.body.data.notifications[0].id);

    // Đánh dấu 1 tin đã đọc và kiểm tra bộ lọc UNREAD / READ
    await controller.setReadStatus(created[0].id, { student_id: '102230099', is_read: true });
    const readOnly = await controller.listNotifications({ student_id: '102230099', read_status: 'READ' });
    assert.equal(readOnly.body.data.notifications.length, 1);
    assert.equal(readOnly.body.data.notifications[0].id, created[0].id);

    const unreadOnly = await controller.listNotifications({ student_id: '102230099', read_status: 'UNREAD' });
    assert.ok(unreadOnly.body.data.notifications.every((n) => n.id !== created[0].id));

    // Đánh dấu tất cả đã đọc
    const markAllRes = await controller.markAllRead({ student_id: '102230099' });
    assert.equal(markAllRes.statusCode, 200);
    assert.equal(markAllRes.body.status, 'success');

    const unreadAfterAll = await controller.listNotifications({ student_id: '102230099', read_status: 'UNREAD' });
    assert.equal(unreadAfterAll.body.data.notifications.length, 0);
    assert.equal(unreadAfterAll.body.data.unread_total, 0);
  });

  test('10. Nhắc cá nhân (REMINDER) không bị ghi đè bởi DEADLINE học vụ và không bị ẩn bởi bộ lọc chủ đề cá nhân hóa', async () => {
    const { controller, services } = createServer(pool);
    const { notificationSvc, deadlineSvc } = services;
    await seedStudent(pool, { student_code: '102230088' });

    // User only follows EVENT notifications in preferences
    await callApi(controller, {
      method: 'PUT',
      url: '/api/v1/students/preferences',
      body: {
        student_code: '102230088',
        is_personalized_enabled: true,
        interested_topics: ['EVENT'],
      },
    });

    const academicNotif = await notificationSvc.ingestNotification({
      title: 'Thông báo xử lý kết quả học tập học kỳ 2',
      content: 'Sinh viên nộp đơn cứu xét trước ngày 20/12/2026.',
      source_channel: 'DUT_TRAINING',
    });

    // Auto-extracted academic deadline exists for this notification
    await deadlineSvc.createDeadline({
      student_id: '102230088',
      notification_id: academicNotif.notification.id,
      title: '[Hạn chót] Thông báo xử lý kết quả học tập học kỳ 2',
      due_date: '2026-12-20T17:00:00Z',
      item_type: 'DEADLINE',
    });

    // Now user creates 2 personal reminders on that same notification
    const t1 = new Date(Date.now() + 2 * 3600 * 1000).toISOString();
    const t2 = new Date(Date.now() + 24 * 3600 * 1000).toISOString();
    await controller.createDeadline({
      student_id: '102230088',
      notification_id: academicNotif.notification.id,
      title: 'Thông báo xử lý kết quả học tập học kỳ 2',
      due_date: t1,
      item_type: 'REMINDER',
    });
    await controller.createDeadline({
      student_id: '102230088',
      notification_id: academicNotif.notification.id,
      title: 'Thông báo xử lý kết quả học tập học kỳ 2',
      due_date: t2,
      item_type: 'REMINDER',
    });

    const listRes = await controller.listDeadlines({ student_id: '102230088' });
    assert.equal(listRes.statusCode, 200);
    const reminders = listRes.body.data.filter((d) => d.item_type === 'REMINDER');
    assert.equal(reminders.length, 2, 'Cả 2 mốc nhắc cá nhân phải được tạo riêng biệt và luôn hiển thị');
  });

  test('11. Bảng tin luôn sắp xếp chặt chẽ theo thời gian mới nhất -> cũ nhất (published_at DESC)', async () => {
    const { services } = createServer(pool);
    const { notificationSvc } = services;
    await seedStudent(pool, {
      student_code: '102230077',
      is_personalized_enabled: true,
      interested_topics: ['EVENT'],
    });

    // Tin khẩn cấp nhưng cũ (tháng 9) không được phép nhảy lên trước tin tháng 12
    const oldEmergency = await notificationSvc.ingestNotification({
      title: '[KHẨN] Thông báo nghỉ bù cũ từ tháng 9',
      content: 'Nghỉ học đột xuất ngày 24/09/2026.',
      source_channel: 'DUT_TRAINING',
      published_at: '2026-09-24T08:00:00.000Z',
    });

    // Tin phù hợp chủ đề EVENT nhưng cũ hơn (01/12)
    const olderEvent = await notificationSvc.ingestNotification({
      title: 'Ngày hội sinh viên Bách Khoa 01/12',
      content: 'Hoạt động ngoại khóa đầu tháng 12.',
      source_channel: 'DUT_STUDENT_AFFAIRS',
      published_at: '2026-12-01T08:00:00.000Z',
    });

    // Tin mới nhất (04/12), khác chủ đề quan tâm của sinh viên
    const newestAcademic = await notificationSvc.ingestNotification({
      title: 'Thông báo lịch đăng ký học phần mới nhất 04/12',
      content: 'Phòng Đào tạo mở cổng đăng ký.',
      source_channel: 'DUT_TRAINING',
      published_at: '2026-12-04T09:00:00.000Z',
    });

    const feedRes = await notificationSvc.getFeedNotifications({
      student_id: '102230077',
      categories: 'ALL',
      limit: 10,
    });

    const ids = feedRes.notifications.map((n) => n.id);
    const idxNewest = ids.indexOf(newestAcademic.notification.id);
    const idxOlderEvent = ids.indexOf(olderEvent.notification.id);
    const idxOldEmergency = ids.indexOf(oldEmergency.notification.id);

    assert.ok(idxNewest !== -1 && idxOlderEvent !== -1 && idxOldEmergency !== -1);
    assert.ok(
      idxNewest < idxOlderEvent && idxOlderEvent < idxOldEmergency,
      `Kỳ vọng thứ tự thời gian giảm dần (newest=${idxNewest}, olderEvent=${idxOlderEvent}, oldEmergency=${idxOldEmergency})`
    );
  });
});

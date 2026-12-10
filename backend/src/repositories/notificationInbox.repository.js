import prisma from "../config/prisma.js";

export function findNotifications({ institutionId, recipientId, unread, skip, take }) {
  return prisma.notification.findMany({
    where: { institutionId, recipientId, ...(unread ? { readAt: null } : {}) },
    orderBy: [{ createdAt: "desc" }, { id: "desc" }],
    skip, take,
    select: { id: true, title: true, body: true, type: true, attendanceCorrectionRequestId: true, readAt: true, createdAt: true },
  });
}

export function countNotifications({ institutionId, recipientId, unread }) {
  return prisma.notification.count({ where: { institutionId, recipientId, ...(unread ? { readAt: null } : {}) } });
}

export async function listNotificationInbox(user, { page, limit, unread }) {
  const recipient = {
    institutionId: user.institutionId,
    recipientId: user.id,
    unread: unread === "true",
  };
  const [total, notifications] = await Promise.all([
    countNotifications(recipient),
    findNotifications({ ...recipient, skip: (page - 1) * limit, take: limit }),
  ]);
  return {
    notifications,
    pagination: { page, limit, total, totalPages: Math.ceil(total / limit) },
  };
}

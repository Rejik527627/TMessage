import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();

/**
 * Демо-данные TMessage.
 *
 * Авторизация в проекте — по номеру телефона и OTP-коду, пароля в схеме нет,
 * поэтому у демо-пользователей заданы только телефоны: на экране входа введите
 * номер и код из ответа `devCode` (dev-режим) или из лога сервера.
 */
async function main() {
  console.log('Заполнение базы данных...');
  console.log();

  const usersData = [
    { phone: '+79990000001', username: 'evgeniy', displayName: 'Евгений', bio: 'Создатель TMessage' },
    { phone: '+79990000002', username: 'anastasia', displayName: 'Анастасия', bio: 'Дизайнер интерфейсов' },
    { phone: '+79990000003', username: 'artem', displayName: 'Артём', bio: 'Frontend разработчик' },
    { phone: '+79990000004', username: 'polina', displayName: 'Полина', bio: 'Backend разработчик' },
    { phone: '+79990000005', username: 'daniil', displayName: 'Даниил', bio: 'DevOps инженер' },
    { phone: '+79990000006', username: 'vladimir', displayName: 'Владимир', bio: 'Product Manager' },
  ];

  const users = await Promise.all(
    usersData.map((u) =>
      prisma.user.upsert({
        where: { phone: u.phone },
        update: { username: u.username, displayName: u.displayName, bio: u.bio },
        create: {
          phone: u.phone,
          username: u.username,
          displayName: u.displayName,
          bio: u.bio,
          isOnline: false,
        },
      })
    )
  );

  console.log(`Создано ${users.length} пользователей`);
  console.log();
  console.log('--- Тестовые аккаунты (вход по номеру + OTP-код) ---');
  for (const user of users) {
    console.log(`  ${user.phone}  @${user.username} (${user.displayName})`);
  }
  console.log();
  console.log('Заполнение завершено!');
}

main()
  .catch(console.error)
  .finally(() => prisma.$disconnect());
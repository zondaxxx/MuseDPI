module.exports = [
  { id: 'gentle', name: 'Мягкий SNI', detail: 'Одно разбиение, без TTL и OOB', tls: ['-s1+s'] },
  { id: 'multisplit', name: 'SNI Multisplit', detail: 'Несколько TCP-фрагментов', tls: ['-s1', '-s1+s', '-s3+s', '-s6+s'] },
  { id: 'mid-sni', name: 'Середина SNI', detail: 'Не зависит от длины имени сервиса', tls: ['-s1', '-s0+sm'] },
  { id: 'tls-record', name: 'TLS Record', detail: 'TLS-запись в середине SNI · экспериментально', tls: ['-r0+sm', '-s1'] },
  { id: 'record-sni-end', name: 'TLS Record: конец SNI', detail: 'Альтернативная граница TLS-записи · экспериментально', tls: ['-r0+se', '-s1+s'] },
  { id: 'record-sni-start', name: 'TLS Record: начало SNI', detail: 'TLS-запись и TCP-разбиение у начала имени · экспериментально', tls: ['-r1+s', '-s1+s'] },
  { id: 'oob-sni', name: 'OOB SNI', detail: 'Срочные TCP-данные у границы SNI · экспериментально', tls: ['-o1+s', '-s3+s', '-s6+s'] },
  { id: 'disorder-sni', name: 'Disorder SNI', detail: 'Другая последовательность TCP-фрагментов · экспериментально', tls: ['-d1', '-s1+s', '-d3+s', '-s6+s'] },
  { id: 'multidisorder-mid', name: 'Multidisorder: середина SNI', detail: 'Перестановка TCP-фрагментов в середине SNI · экспериментально', tls: ['-d1', '-d0+sm'] },
  { id: 'sni-bounds', name: 'Границы SNI', detail: 'Разбиение по началу, +3 и концу SNI · экспериментально', tls: ['-s0+s', '-s3+s', '-s-1+se'] },
  { id: 'record-disorder', name: 'TLS Record + Disorder', detail: 'TLS-запись в середине SNI и перестановка TCP · экспериментально', tls: ['-r0+sm', '-d1', '-d3+s'] },
  { id: 'oob-record', name: 'OOB + TLS Record', detail: 'Срочные TCP-данные и TLS-запись у конца SNI · экспериментально', tls: ['-o1', '-r-5+se'] }
];

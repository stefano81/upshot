/// The operator's one command for the service (#120). A thin
/// dispatcher over the command implementations the standalone npm
/// aliases also run — pending, approve/reject, promote, enroll-qr,
/// review, export, recompute-fuse — plus the status view and the
/// offline verify. One credential-resolution story (shared.ts), one
/// help surface.
///
///   npm run admin -- <command> [options]
///
/// Every service command takes [--endpoint <url>] (default the
/// official instance; http://localhost:8787 against a local
/// `npm run dev`). The standalone aliases (`npm run pending`,
/// `npm run export`, …) remain as shortcuts to the same code.

import { argv, exit } from 'node:process';
import { run as decide } from './decide';
import { run as enrollQr } from './enroll-qr';
import { run as exportCorpus } from './export';
import { run as pending } from './pending';
import { run as promote } from './promote-admin';
import { run as purgeEnrollments } from './purge-enrollments';
import { run as recomputeFuse } from './recompute-fuse';
import { run as review } from './review';
import { type Cli, fail, isMainModule, terminalSafe } from './shared';
import { run as status } from './status';
import { run as verify } from './verify';

type Command = {
  name: string;
  summary: string;
  run: (args: string[], cli: Cli) => Promise<void>;
};

const commands: Command[] = [
  { name: 'status', summary: 'one-glance service state + export cadence', run: status },
  { name: 'pending', summary: 'list pending enrollment requests', run: pending },
  {
    name: 'approve',
    summary: 'approve a pending enrollment (id prefix)',
    run: (args, cli) => decide('approve', args, cli),
  },
  {
    name: 'reject',
    summary: 'reject a pending enrollment (id prefix)',
    run: (args, cli) => decide('reject', args, cli),
  },
  { name: 'promote', summary: 'promote a registered device to admin', run: promote },
  {
    name: 'purge-enrollments',
    summary: 'delete expired/old enrollment rows and rate counters',
    run: purgeEnrollments,
  },
  {
    name: 'recompute-fuse',
    summary: 'rebase the budget fuse to actual R2 occupancy',
    run: recomputeFuse,
  },
  { name: 'enroll-qr', summary: 'mint enrollment codes and render their QRs', run: enrollQr },
  {
    name: 'review',
    summary: 'image review: list, pull, approve, reject, history, purge',
    run: review,
  },
  { name: 'export', summary: 'verified corpus export (--out <dir>)', run: exportCorpus },
  { name: 'verify', summary: 're-verify a local corpus against its manifest', run: verify },
];

function helpText(): string {
  return [
    'usage: npm run admin -- <command> [options]',
    '',
    'commands:',
    ...commands.map((command) => `  ${command.name.padEnd(10)} ${command.summary}`),
    '',
    '  --endpoint <url>  service base URL (all service commands); default the',
    '                    official instance; http://localhost:8787 for local dev',
    '  -h, --help        this help',
  ].join('\n');
}

function usage(): never {
  console.error(helpText());
  exit(2);
}

async function main(): Promise<void> {
  const [commandName, ...rest] = argv.slice(2);
  if (commandName === undefined) usage();
  if (commandName === 'help' || commandName === '--help' || commandName === '-h') {
    console.log(helpText());
    return;
  }
  const command = commands.find((candidate) => candidate.name === commandName);
  if (command === undefined) {
    console.error(`unknown command: ${terminalSafe(commandName)}\n`);
    usage();
  }
  const cli: Cli = {
    prog: `npm run admin -- ${command.name}`,
    sibling: (name) => `npm run admin -- ${name}`,
  };
  try {
    await command.run(rest, cli);
  } catch (error) {
    fail(error);
  }
}

if (isMainModule(import.meta.url)) {
  await main();
}

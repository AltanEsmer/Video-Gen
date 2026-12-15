import { link } from 'node:fs/promises';

export async function publishFresh(staged, output) {
  try {
    await link(staged, output);
  } catch (error) {
    if (error.code === 'EEXIST') throw new Error(`Output already exists: ${output}`);
    throw error;
  }
}

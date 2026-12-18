import { Manifest, TestDetail } from '../shared/types';

const detailCache = new Map<string, TestDetail>();

export async function fetchManifest(basePath = './data/manifest.json'): Promise<Manifest> {
  const res = await fetch(basePath, { cache: 'no-cache' });
  if (!res.ok) {
    throw new Error(`HTTP ${res.status} loading ${basePath}`);
  }
  const data = (await res.json()) as Manifest;
  if (data.schemaVersion !== 1) {
    throw new Error(`Unsupported manifest schemaVersion: ${String((data as unknown as Record<string, unknown>).schemaVersion)}`);
  }
  return data;
}

export async function fetchTestDetail(detailPath: string): Promise<TestDetail> {
  const cached = detailCache.get(detailPath);
  if (cached) return cached;

  const url = detailPath.startsWith('./') || detailPath.startsWith('/') || detailPath.startsWith('http')
    ? detailPath
    : `./${detailPath}`;

  const res = await fetch(url);
  if (!res.ok) {
    throw new Error(`HTTP ${res.status} loading ${url}`);
  }
  const data = (await res.json()) as TestDetail;
  if (detailCache.size > 200) {
    const oldest = detailCache.keys().next().value;
    if (oldest) detailCache.delete(oldest);
  }
  detailCache.set(detailPath, data);
  return data;
}

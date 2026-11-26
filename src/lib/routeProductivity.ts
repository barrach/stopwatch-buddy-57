import { normalizeToHundred } from "@/lib/hourlyAverageCalc";

export interface RouteObservation {
  rota_id: string;
  obra_id: string;
  descricao: string;
  rotas?: { nome: string } | null;
  obras?: { nome: string } | null;
}

export interface RouteProductivityRow {
  id: string;
  name: string;
  total: number;
  productivity: number;
  [key: string]: string | number;
}

/** Keep route IDs distinct even when contracts reuse the same route name. */
export function aggregateRouteProductivity<T extends RouteObservation>(
  records: T[], descriptions: string[], getHH: (record: T) => number,
  getParent: (record: T) => string, normalizeDescription: (name: string) => string,
  showContract: boolean,
): RouteProductivityRow[] {
  const groups = new Map<string, { id: string; name: string; total: number; productive: number; values: Record<string, number> }>();
  for (const record of records) {
    let group = groups.get(record.rota_id);
    if (!group) {
      const routeName = record.rotas?.nome || "Sem rota";
      group = { id: record.rota_id, name: showContract ? `${routeName} · ${record.obras?.nome || "Sem contrato"}` : routeName, total: 0, productive: 0, values: {} };
      groups.set(record.rota_id, group);
    }
    const weight = getHH(record);
    const description = normalizeDescription(record.descricao || "Sem descrição");
    group.total += weight;
    group.values[description] = (group.values[description] || 0) + weight;
    if (getParent(record) === "Produtivo") group.productive += weight;
  }
  return Array.from(groups.values()).filter(group => group.total > 0).map(group => ({
    id: group.id, name: group.name, total: group.total,
    productivity: group.productive / group.total * 100,
    ...normalizeToHundred(descriptions, descriptions.map(name => group.values[name] || 0)),
  })).sort((a, b) => b.productivity - a.productivity || a.name.localeCompare(b.name));
}
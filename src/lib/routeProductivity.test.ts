import { describe, expect, it } from "vitest";
import { aggregateRouteProductivity } from "./routeProductivity";

const record = (route: string, contract: string, quantity: number, parent: string, description = parent) => ({
  rota_id: route, obra_id: contract, descricao: description, quantity, parent,
  rotas: { nome: "ROTA 1" }, obras: { nome: contract },
});
const aggregate = (records: ReturnType<typeof record>[]) => aggregateRouteProductivity(
  records, ["Produtivo", "Suplementar", "NPE"], r => r.quantity, r => r.parent, name => name, true,
);
describe("route productivity", () => {
  it("keeps equally named routes from different contracts separate", () => {
    const rows = aggregate([record("a", "OXICORTE", 3, "Produtivo"), record("b", "RHODIA", 1, "NPE")]);
    expect(rows.map(row => row.id)).toEqual(["a", "b"]);
    expect(rows.map(row => row.productivity)).toEqual([100, 0]);
  });
  it("uses HH weights including NPE in the denominator and normalizes to 100%", () => {
    const [row] = aggregate([record("a", "OXICORTE", 6, "Produtivo"), record("a", "OXICORTE", 2, "Suplementar"), record("a", "OXICORTE", 2, "NPE")]);
    expect(row.productivity).toBe(60);
    expect([row.Produtivo, row.Suplementar, row.NPE]).toEqual([60, 20, 20]);
  });
  it("classifies productivity by parent, not description", () => {
    const [row] = aggregate([record("a", "OXICORTE", 5, "Suplementar", "Produtivo")]);
    expect(row.productivity).toBe(0);
  });
});
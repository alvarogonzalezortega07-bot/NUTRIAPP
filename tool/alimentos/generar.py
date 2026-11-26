"""Genera assets/alimentos/alimentos_usda.json a partir de USDA FoodData
Central (SR Legacy, abril 2018, dominio público CC0 1.0).

Los valores proceden íntegramente del archivo oficial; un nutriente sin dato
queda como null (nunca como 0)."""
import csv, io, json, sys, urllib.request, zipfile, datetime

URL = "https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_sr_legacy_food_csv_2018-04.zip"
NUTRIENTES = {  # nutrient_nbr -> clave
    208: "kcal", 203: "proteina_g", 204: "grasa_g", 205: "carbohidratos_g",
    291: "fibra_g", 269: "azucares_g", 606: "grasa_saturada_g", 307: "sodio_mg",
    301: "calcio_mg", 303: "hierro_mg", 304: "magnesio_mg", 306: "potasio_mg",
    401: "vitamina_c_mg", 328: "vitamina_d_ug", 418: "vitamina_b12_ug",
}

def leer(z, sufijo):
    nombre = next(n for n in z.namelist() if n.endswith(sufijo))
    return csv.DictReader(io.TextIOWrapper(z.open(nombre), encoding="utf-8"))

def leer_exacto(z, archivo):
    """Lee el CSV cuyo nombre base es exactamente `archivo`."""
    nombre = next(n for n in z.namelist() if n.split("/")[-1] == archivo)
    return csv.DictReader(io.TextIOWrapper(z.open(nombre), encoding="utf-8"))

def main(seleccion, salida, informe):
    datos = urllib.request.urlopen(URL, timeout=300).read()
    z = zipfile.ZipFile(io.BytesIO(datos))
    nut_id = {}
    for f in leer_exacto(z, "nutrient.csv"):
        try:
            nbr = int(float(f["nutrient_nbr"]))
        except (TypeError, ValueError):
            continue
        if nbr in NUTRIENTES:
            nut_id[f["id"]] = NUTRIENTES[nbr]
    por_desc = {}
    for f in leer_exacto(z, "food.csv"):
        por_desc[f["description"]] = f["fdc_id"]
    sel = json.load(open(seleccion, encoding="utf-8"))
    lineas, faltan = [], []
    fdc_buscados = {}
    for a in sel:
        fdc = por_desc.get(a["usda"])
        if fdc is None:
            fichas = [t for t in a["usda"].lower().replace(",", " ").split() if len(t) > 3]
            puntos = sorted(((sum(t in d.lower() for t in fichas), d) for d in por_desc), key=lambda x: (-x[0], len(x[1])))
            cand = [d for _, d in puntos[:10]]
            faltan.append(a["id"])
            lineas.append(f"NO ENCONTRADO {a['id']}: {a['usda']}\n  candidatos: " + "\n    ".join(cand))
        else:
            fdc_buscados[fdc] = a
    valores = {fdc: {} for fdc in fdc_buscados}
    for f in leer_exacto(z, "food_nutrient.csv"):
        fdc = f["fdc_id"]
        if fdc in valores and f["nutrient_id"] in nut_id:
            valores[fdc][nut_id[f["nutrient_id"]]] = round(float(f["amount"]), 3)
    alimentos = []
    for fdc, a in fdc_buscados.items():
        v = valores[fdc]
        por100 = {k: v.get(k) for k in NUTRIENTES.values()}
        if None in (por100["kcal"], por100["proteina_g"], por100["grasa_g"], por100["carbohidratos_g"]):
            faltan.append(a["id"])
            lineas.append(f"MACROS INCOMPLETOS {a['id']}: {por100}")
            continue
        alimentos.append({
            "id": a["id"], "nombre": a["nombre"], "grupo": a["grupo"],
            "alergenos": a["alergenos"], "fdc_id": int(fdc),
            "descripcion_usda": a["usda"], "por_100g": por100,
            "roles": a.get("roles", []),
            "frecuencia": a.get("frecuencia", 2),
            **({"racion_g": a["racion_g"]} if "racion_g" in a else {}),
        })
    alimentos.sort(key=lambda x: x["id"])
    resultado = {
        "fuente": "USDA FoodData Central, SR Legacy (abril 2018)",
        "licencia": "CC0 1.0 Universal (dominio público)",
        "url": URL,
        "generado": datetime.datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ"),
        "nota": "Valores por 100 g de porción comestible. null = sin dato.",
        "alimentos": alimentos,
    }
    json.dump(resultado, open(salida, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    lineas.insert(0, f"Seleccionados: {len(sel)} | generados: {len(alimentos)} | con problemas: {len(set(faltan))}")
    open(informe, "w", encoding="utf-8").write("\n".join(lineas) + "\n")
    print("\n".join(lineas))
    return 1 if faltan else 0

if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:4]))

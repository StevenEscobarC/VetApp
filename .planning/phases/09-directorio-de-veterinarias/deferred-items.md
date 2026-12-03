
## From 09-05 (for 09-14)
- solicitarCita converts the date to the Bogotá day: the request form must pass a moment inside the chosen Bogotá day (e.g. deBogota(y, m, d, 12)), never DateTime.utc(y, m, d).

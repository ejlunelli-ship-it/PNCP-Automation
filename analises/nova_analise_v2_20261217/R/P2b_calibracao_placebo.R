# =============================================================================
# P2b — calibração das estatísticas observadas de A2 e A5 pela distribuição dos
# placebos com dados reais do P2 (D1: permutação pelo escore; D2: adoção fictícia).
# p calibrado = (#{|t_placebo| >= |t_obs|} + 1) / (R + 1); idem para |beta|.
# Motivo: no P2, os placebos rejeitam 10–20% a 5% nominal (CR1 e escores), então
# os p nominais de A2/A5 não têm o tamanho anunciado.
# =============================================================================
library(data.table)
dir <- "D:/nova analise segunda versao/resultados/P2_validacao_inferencia"
r <- fread(file.path(dir, "2_placebos_replicas.csv")); o <- fread(file.path(dir, "1_wcr_classico_vs_escores.csv"))
r[, t := beta / ep]
cal <- rbindlist(lapply(o$espec, function(s) {
  to <- abs(o[espec == s, beta / ep_cr1]); bo <- abs(o[espec == s, beta])
  r[espec == s, .(espec = s, beta_obs = o[espec == s, beta], t_obs = to, replicas = .N,
                  sd_beta_placebo = sd(beta), ep_medio_placebo = mean(ep), q95_abs_t_placebo = quantile(abs(t), .95),
                  p_calibrado_t = (sum(abs(t) >= to) + 1) / (.N + 1),
                  p_calibrado_beta = (sum(abs(beta) >= bo) + 1) / (.N + 1)), by = desenho]
}))
fwrite(cal, file.path(dir, "3_calibracao_pelos_placebos.csv"), bom = TRUE)
print(cal)

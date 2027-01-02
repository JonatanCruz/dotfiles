# 0001. Qué impide integrar y qué sólo avisa

La guía la escriben varias personas a la vez y es normal enlazar una página que llega en otro
cambio. Por eso un enlace roto sólo avisa: se ve en el resumen de la corrida y no la detiene.

Lo que sí la detiene es una revisión que no corrió: un aviso que falta se confunde con que
todo está bien.

Los enlaces de la guía se escriben `[texto](destino)`, en un solo renglón y sin paréntesis ni
espacios en el destino, que va tal cual se llama el archivo. Los que empiezan con un protocolo (`https:`, `mailto:`) y los que son
sólo un ancla (`#riego`) no se revisan.

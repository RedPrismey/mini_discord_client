# MiniDiscord

## Phase 1

### Question 1

On utilise un `Process.monitor/1` afin de recevoir un signal `DOWN` quand un client meurt

### Question 2

Si on implémente pas `handle_info({:DOWN, ...})`, le serveur ne prendra jamais en compte le fait qu'une personne quitte le salon, et donc qu'à mesure la liste des pid contienne de plus en plus de pid morts.

### Question 3

`handle_call` est synchrone, et renvoit `{:reply, réponse, nouvel_état}`, alors qu'un `handle_cast` est asynchrone et renvoit `{:noreply, nouvel_état}`. Un broadcast est un cast parce que le client veut juste envoyer le message à tout le monde, et n'a pas besoin de retour (utiliser une fonction synchrone ralentirait l'application sans réel bénéfice).

## Phase 2

### Question 1

Dans la console, on voit `true`, et si on relance `{:via, Registry, {MiniDiscord.Registry, "général"}} |> GenServer.whereis() |> IO.inspect(label: "PID du salon")`, on observe que le pid n'est pas nul, donc que le salon s'est relancé.

### Question 2

La stratégie `:one_for_one` ne redémarre que le processus planté ou killed, tandis que la stratégie `:one_for_all` relance tout si un seul plante.

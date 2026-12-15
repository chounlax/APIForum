#!/bin/bash
# =====================================================================
#  Tests de contrôle d'accès de l'API du forum
#  À lancer UNIQUEMENT sur l'API en local (crée et supprime des données) :
#    php bin/console doctrine:fixtures:load -n
#    symfony server:start -d --no-tls --port=8766
#    bash tests/test-securite.sh
#  Chaque ligne affiche OK si l'API répond le code HTTP attendu :
#  401 = pas connecté, 403 = connecté mais pas le droit, 422 = données refusées.
# =====================================================================
B=${API_URL:-http://127.0.0.1:8766/api}
LD='Content-Type: application/ld+json'; MP='Content-Type: application/merge-patch+json'
code() { curl -s -o /tmp/r.json -w '%{http_code}' "$@"; }
ok() { if [ "$2" = "$3" ]; then echo "OK   $1 ($2)"; else echo "ÉCHEC $1 : attendu $3, reçu $2"; cat /tmp/r.json | head -c 300; echo; fi; }
MDP_A='Alice#Test2026'; MDP_B='Bobby#Test2026'
ok "Inscription Alice" $(code -X POST $B/users -H "$LD" -d "{\"email\":\"alice@test.fr\",\"password\":\"$MDP_A\",\"nom\":\"Martin\",\"prenom\":\"Alice\"}") 201
A=$(python3 -c "import json;print(json.load(open('/tmp/r.json'))['id'])")
ok "Inscription Bob" $(code -X POST $B/users -H "$LD" -d "{\"email\":\"bob@test.fr\",\"password\":\"$MDP_B\",\"nom\":\"Durand\",\"prenom\":\"Bob\"}") 201
Bo=$(python3 -c "import json;print(json.load(open('/tmp/r.json'))['id'])")
ok "Inscription mot de passe faible refusée" $(code -X POST $B/users -H "$LD" -d '{"email":"c@test.fr","password":"faible","nom":"X","prenom":"Y"}') 422
ok "Inscription sans mot de passe refusée" $(code -X POST $B/users -H "$LD" -d '{"email":"d@test.fr","nom":"X","prenom":"Y"}') 422
ok "Inscription en se donnant ROLE_ADMIN : rôle ignoré" $(code -X POST $B/users -H "$LD" -d "{\"email\":\"e@test.fr\",\"password\":\"$MDP_A\",\"nom\":\"X\",\"prenom\":\"Y\",\"roles\":[\"ROLE_ADMIN\"]}") 201
login() { curl -s -X POST $B/authentication_token -H 'Content-Type: application/json' -d "{\"email\":\"$1\",\"password\":\"$2\"}"; }
TE=$(login e@test.fr "$MDP_A" | python3 -c "import sys,json;print(json.load(sys.stdin)['data']['roles'])"); ok "  -> rôles de e@test.fr" "$TE" "['ROLE_USER']"
TA=$(login alice@test.fr "$MDP_A" | python3 -c "import sys,json;print(json.load(sys.stdin)['token'])")
TB=$(login bob@test.fr "$MDP_B" | python3 -c "import sys,json;print(json.load(sys.stdin)['token'])")
HA="Authorization: Bearer $TA"; HB="Authorization: Bearer $TB"
echo "--- Messages"
M1=$(curl -s "$B/messages" | python3 -c "import sys,json;print(json.load(sys.stdin)['member'][0]['id'])")
ok "Visiteur lit les messages" $(code $B/messages) 200
ok "Visiteur publie : refusé" $(code -X POST $B/messages -H "$LD" -d "{\"titre\":\"t\",\"contenu\":\"c\",\"datePoste\":\"2026-12-14T10:00:00+00:00\",\"user\":\"/api/users/$A\"}") 401
ok "Visiteur supprime un message existant : refusé" $(code -X DELETE $B/messages/$M1) 401
ok "Visiteur modifie un message existant : refusé" $(code -X PATCH $B/messages/$M1 -H "$MP" -d '{"titre":"pirate"}') 401
ok "Alice publie en son nom" $(code -X POST $B/messages -H "$LD" -H "$HA" -d "{\"titre\":\"Bonjour\",\"contenu\":\"Message d'Alice\",\"datePoste\":\"2026-12-14T10:00:00+00:00\",\"user\":\"/api/users/$A\"}") 201
M=$(python3 -c "import json;print(json.load(open('/tmp/r.json'))['id'])")
ok "Alice publie au nom de Bob : refusé" $(code -X POST $B/messages -H "$LD" -H "$HA" -d "{\"titre\":\"Faux\",\"contenu\":\"c\",\"datePoste\":\"2026-12-14T10:00:00+00:00\",\"user\":\"/api/users/$Bo\"}") 403
ok "Bob modifie le message d'Alice : refusé" $(code -X PATCH $B/messages/$M -H "$MP" -H "$HB" -d '{"titre":"pirate"}') 403
ok "Bob supprime le message d'Alice : refusé" $(code -X DELETE $B/messages/$M -H "$HB") 403
ok "Alice modifie son message" $(code -X PATCH $B/messages/$M -H "$MP" -H "$HA" -d '{"titre":"Bonjour modifié"}') 200
ok "Alice essaie de donner son message à Bob" $(code -X PATCH $B/messages/$M -H "$MP" -H "$HA" -d "{\"user\":\"/api/users/$Bo\"}") 200
R=$(curl -s $B/messages/$M | python3 -c "import sys,json;print(json.load(sys.stdin)['user']['@id'])"); ok "  -> l'auteur reste Alice (champ ignoré)" "$R" "/api/users/$A"
ok "PUT sur un message n'existe plus" $(code -X PUT $B/messages/$M -H "$LD" -H "$HA" -d '{"titre":"x","contenu":"y"}') 405
ok "Alice supprime son message" $(code -X DELETE $B/messages/$M -H "$HA") 204
echo "--- Comptes"
ok "Liste des membres publique" $(code $B/users) 200
ok "Visiteur lit la fiche (e-mail) d'Alice : refusé" $(code $B/users/$A) 401
ok "Bob (connecté) lit la fiche d'Alice" $(code $B/users/$A -H "$HB") 200
ok "Bob modifie le compte d'Alice : refusé" $(code -X PATCH $B/users/$A -H "$MP" -H "$HB" -d '{"nom":"Pirate"}') 403
ok "Bob supprime le compte d'Alice : refusé" $(code -X DELETE $B/users/$A -H "$HB") 403
ok "Alice tente de se donner ROLE_ADMIN" $(code -X PATCH $B/users/$A -H "$MP" -H "$HA" -d '{"roles":["ROLE_ADMIN"]}') 200
R=$(login alice@test.fr "$MDP_A" | python3 -c "import sys,json;print(json.load(sys.stdin)['data']['roles'])"); ok "  -> rôles d'Alice inchangés" "$R" "['ROLE_USER']"
ok "Alice change seulement son nom" $(code -X PATCH $B/users/$A -H "$MP" -H "$HA" -d '{"nom":"Martin-Dupont"}') 200
R=$(login alice@test.fr "$MDP_A" | python3 -c "import sys,json;print('token' in json.load(sys.stdin))"); ok "  -> Alice se connecte toujours" "$R" "True"
ok "Alice essaie de changer son mot de passe par PATCH" $(code -X PATCH $B/users/$A -H "$MP" -H "$HA" -d '{"password":"EnClair#2026xx"}') 200
R=$(login alice@test.fr "$MDP_A" | python3 -c "import sys,json;print('token' in json.load(sys.stdin))"); ok "  -> champ ignoré : l'ancien mot de passe marche toujours" "$R" "True"
ok "PUT sur un compte n'existe plus" $(code -X PUT $B/users/$A -H "$LD" -H "$HA" -d '{"nom":"X"}') 405
ok "Le mot de passe n'apparaît pas dans la fiche du compte" "$(curl -s $B/users/$A -H "$HA" | grep -c -i password)" 0
ok "Inscription avec un e-mail déjà pris : refusée" $(code -X POST $B/users -H "$LD" -d "{\"email\":\"bob@test.fr\",\"password\":\"$MDP_B\",\"nom\":\"X\",\"prenom\":\"Y\"}") 422


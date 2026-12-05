import os
R=os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'resources/quests/')
def q(qid, title, desc, obj, kind, target, count, giver, req, minl, xp, gold, rar, done):
    t='[gd_resource type="Resource" script_class="QuestData" format=3]\n\n[ext_resource type="Script" path="res://scripts/data/quest_data.gd" id="1_q"]\n\n[resource]\nscript = ExtResource("1_q")\n'
    t+='id = &"%s"\ntitle = "%s"\ndescription = "%s"\nobjective = "%s"\n' % (qid,title,desc,obj)
    if kind!='kill': t+='kind = &"%s"\n' % kind
    t+='target = &"%s"\n' % target
    if count>1: t+='count = %d\n' % count
    t+='giver = &"%s"\nrequires = PackedStringArray(%s)\nmin_level = %d\nxp_reward = %d\ngold_reward = %d\nitem_rewards = PackedStringArray("@equipment")\nreward_rarity = %d\ncompletion_text = "%s"\n' % (giver, ', '.join('"%s"'%r for r in req), minl, xp, gold, rar, done)
    open(R+qid+'.tres','w',encoding='utf-8').write(t); print(qid)
q('q15_jackals','Шакалы у оазиса','Старейшина Хасан просит отогнать стаи пустынных шакалов, что воруют воду и скот у оазиса.','Убить пустынных шакалов','kill','desert_jackal',15,'desert_elder',[],12,3000,600,2,'Оазис снова спит спокойно. Пустыня благодарит тебя.')
q('q16_tomb','Проклятие фараона','Из Гробницы фараона по ночам выходят мумии. Узнай, что там творится, и уничтожь нежить.','Уничтожить мумий','kill','sand_mummy',14,'desert_elder',['q15_jackals'],16,5000,900,3,'Печати гробницы снова целы. Но что-то пробудило Колосса…')
q('q17_colossus','Песчаный Колосс','В храме на севере пустыни ожил древний Колосс. Пока он стоит, караваны не пройдут.','Победить Песчаного Колосса','boss','sand_colossus',1,'desert_elder',['q16_tomb'],22,14000,3000,4,'Колосс пал! Твоё имя высекут на обелисках солнца.')
q('q18_frost_wolves','Волчий перевал','Капитан Ингвар просит расчистить Волчий перевал — снежные волки нападают на патрули.','Убить снежных волков','kill','frost_wolf',16,'ice_captain',[],25,9000,1300,3,'Патрули вернулись целыми. Отличная работа, воин.')
q('q19_barrow','Курган мертвецов','В кургане поднялись ледяные мертвецы. Застава не выдержит, если они придут все разом.','Уничтожить ледяных мертвецов','kill','frost_dead',16,'ice_captain',['q18_frost_wolves'],29,13000,1900,3,'Курган затих. Но горы дрожат — Великан проснулся.')
q('q20_giant','Ледяной Великан','Ледяной Великан спустился с трона и замораживает всё живое. Останови его.','Победить Ледяного Великана','boss','ice_giant',1,'ice_captain',['q19_barrow'],35,32000,5000,4,'Великан повержен! Северные песни будут о тебе.')
q('q21_hellhounds','Гончие преисподней','Паладин Аурелий просит проредить стаи адских гончих у стен оплота.','Убить адских гончих','kill','hellhound',18,'hell_paladin',[],38,18000,2600,3,'Стены оплота устояли. Свет не угас благодаря тебе.')
q('q22_citadel','Цитадель палачей','Демоны-палачи собираются в цитадели для похода на оплот. Ударь первым.','Убить демонов-палачей','kill','demon_brute',15,'hell_paladin',['q21_hellhounds'],43,26000,3800,4,'Поход демонов сорван. Остался лишь их Владыка.')
q('q23_ash_lord','Владыка Пепла','На Пламенном троне восседает Владыка Пепла — источник всей тьмы Этерии. Победи его.','Победить Владыку Пепла','boss','ash_lord',1,'hell_paladin',['q22_citadel'],47,60000,10000,5,'Владыка Пепла низвергнут! Этерия свободна — и ты её величайший герой.')

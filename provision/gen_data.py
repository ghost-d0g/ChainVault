#!/usr/bin/env python3
import json
import os
import random
import sys
from datetime import date, timedelta

SEED = 2026
N_DOCTORS, N_PATIENTS, N_APPOINTMENTS, N_SESSIONS, N_NOTES, N_RX = 12, 500, 2000, 60, 800, 400

FIRST="Anna Ben Clara David Emma Felix Greta Hans Ida Jonas Klara Lukas Mia Nico Olga Paul Rita Sven Tina Uwe".split()
LAST = "Bauer Becker Fischer Hoffmann Keller Koch Krause Lang Meyer Neumann Richter Schimdt Schulz Wagner Weber Wolf".split()
CITY = "Berlin Hamburg Munich Cologne Frankfurt Stuttgart Dresden Leipzig Bremen Hannover".split()
SPECIALITY = ["General practice", "Cardiology", "Dermatology", "Orthopedics", "Pediatrics", "Neurology"]
REASON = ["Check-up", "Flu symptoms", "Back pain", "Vaccination", "Follow-up", "Blood-test", "Headache", "Skin rash"]
NOTE = ["Mild symptoms", "Rest", "Follow-up in two weeks", "Blood pressure normal", "Medication", "Review", "Referred", "Rest"]
DRUG = ["TBpo", "Paracetamol", "Acilin", "Certizine", "Omeprazole"]
DOSE = ["100 mg", "200 mg", "400 mg", "500 mg"]

out = sys.argv[1] if len(sys.argv)>1 else "/tmp/seed"
os.makedirs(out, exist_ok=True)
r = random.Random(SEED)

def day(start=date(2025, 1, 1), span=700):
    return start + timedelta(days=r.randrange(span))

def person():
    return f"{r.choice(FIRST)} {r.choice(LAST)}"

def q(v): 
    return "'" + str(v).replace("'","''") + "'"

def insert(table, rows):
    return f"INSERT INTO {table} VALUES" + ",".join("("+",".join(q(v) for v in row) +")"for row in rows) +";\n"


#pgsql

doctors = [(i,"Dr."+ person(),r.choice(SPECIALITY)) for i in range(1,N_DOCTORS+1)]
patients = []
for i in range (1, N_PATIENTS+1):
    n = person()
    patients.append((i,n,day(date(1940,1,1),27000),r.choice(CITY),f"INS-{r.randrange(10**8):08d}",n.lower().replace(" ",".") + f"{i}@example.com"))
appointments = [(i,r.randint(1,N_PATIENTS),r.randint(1,N_DOCTORS),day(),r.choice(REASON)) for i in range(1, N_APPOINTMENTS+1)] 
with open (f"{out}/pg.sql","w") as f:
    f.write("BEGIN;\n"
            "CREATE TABLE doctors(id integer PRIMARY KEY, name text, speciality text);\n"
            "CREATE TABLE patients(id integer PRIMARY KEY, name text, birth_date date, city text,insurance_no text, email text);\n"
            "CREATE TABLE appointments (id integer PRIMARY KEY,patient_id integer,doctor_id integer,visit_date date, reason text);\n")
    f.write(insert("doctors",doctors)+insert("patients",patients)+insert("appointments",appointments)+"COMMIT;\n")
#Redis

lines = [f"SET session:{r.getrandbits(64):016x} doctor:{r.randint(1,N_DOCTORS)}" for _ in range(N_SESSIONS)]
for d in range(1,N_DOCTORS+1):
    waiting = r.sample(range(1,N_PATIENTS+1),r.randint(5,10))
    lines.append(f"RPUSH waiting:{d} "+" ".join(map(str,waiting)))
with open(f"{out}/redis.txt","w") as f:
        f.write("\n".join(lines)+"\n")
#MongoDB

notes = [{"patient":r.randint(1,N_PATIENTS), "doctor":r.randint(1,N_DOCTORS),"date" : str(day()), "text":r.choice(NOTE)}
            for _ in range(N_NOTES)]
prescriptions=[{"patient":r.randint(1,N_PATIENTS),"drug":r.choice(DRUG),"dose":r.choice(DOSE)} for _ in range(N_RX)]
with open(f"{out}/mongo.js","w") as f :
    f.write("const d =db.getSiblingDB('lab');\n"
    f"d.notes.insertMany({json.dumps(notes)});\n"
    f"d.prescriptions.insertMany({json.dumps(prescriptions)});\n")

print(f"generated {N_DOCTORS} doctors, {N_PATIENTS} patients,{N_APPOINTMENTS} appointments, "
 f"{N_SESSIONS} sessions, {N_NOTES} notes,{N_RX} prescriptions in {out}")   


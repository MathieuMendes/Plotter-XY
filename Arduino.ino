#include "MeOrion.h"
#include <SoftwareSerial.h>

MeStepper stepper1(PORT_1);
MeStepper stepper2(PORT_2);
MeLimitSwitch button1(PORT_6, SLOT1);
MeLimitSwitch button2(PORT_6, SLOT2);
MeLimitSwitch button3(PORT_4, SLOT1);
MeLimitSwitch button4(PORT_4, SLOT2);
MeLEDMatrix display(PORT_5);

const int STEPS_PER_CM = 200;

enum State {
  MOTEUR2_RUN,
  MOTEUR1_RUN,
  MOTEUR1_STEP_WAIT,
  MOTEUR1_STEP_MOVE,
  MOTEUR2_FINAL_STEP,
  PAUSE_BEFORE_REPEAT
};

State currentState = MOTEUR2_RUN;
unsigned long waitStart = 0;
int dir1 = 1;
int dir2 = 1;
bool lastBtn1 = false;
bool lastBtn2 = false;
bool lastBtn3 = false;
bool lastBtn4 = false;

void setup() {
  Serial.begin(9600);
  Serial.println("En attente de START depuis MATLAB...");
  while (!Serial.available());
  String command = Serial.readStringUntil('\n');
  command.trim();
  if (command != "START") {
    Serial.println("Commande non reconnue. Arrêt.");
    while (1);
  }

  Serial.println("Commande START reçue, initialisation...");
  stepper1.setMaxSpeed(1000);
  stepper1.setAcceleration(20000);
  stepper2.setMaxSpeed(1000);
  stepper2.setAcceleration(20000);
  stepper2.moveTo(1000000);
  Serial.println("Moteur2 démarre");
}

void loop() {
  bool s1 = button1.touched();
  bool s2 = button2.touched();
  bool s3 = button3.touched();
  bool s4 = button4.touched();

  if (s3) {
    Serial.println("Emergency stop : bouton 3 appuyé, tout s’arrête !");
    stepper1.moveTo(stepper1.currentPosition());
    stepper2.moveTo(stepper2.currentPosition());
    while (1);
  }

  switch (currentState) {
    case MOTEUR2_RUN:
      if ((s3 && !lastBtn3) || (s4 && !lastBtn4)) {
        Serial.println("Moteur2 : bouton détecté -> recul 1cm et moteur1 démarre");
        reculerEtStopper(stepper2, dir2);
        stepper1.moveTo(stepper1.currentPosition() + 1000000 * dir1);
        currentState = MOTEUR1_RUN;
      }
      stepper2.run();
      break;

    case MOTEUR1_RUN:
      if ((s1 && !lastBtn1) || (s2 && !lastBtn2)) {
        Serial.println("Moteur1 : bouton détecté -> recul 1cm et passe en pas-à-pas");
        reculerEtStopper(stepper1, dir1);
        waitStart = millis();
        currentState = MOTEUR1_STEP_WAIT;
      }
      stepper1.run();
      break;

    case MOTEUR1_STEP_WAIT:
      if (millis() - waitStart >= 4000) {
        stepper1.moveTo(stepper1.currentPosition() + dir1 * STEPS_PER_CM);
        Serial.println("STEP_MESURE_Z21");
        currentState = MOTEUR1_STEP_MOVE;
      }
      break;

    case MOTEUR1_STEP_MOVE:
      if ((s1 && !lastBtn1) || (s2 && !lastBtn2)) {
        Serial.println("Moteur1 : bouton détecté en pas-à-pas -> recul 1cm, stop moteur1, moteur2 avance 1cm");
        reculerEtStopper(stepper1, dir1);
        stepper2.moveTo(stepper2.currentPosition() + dir2 * STEPS_PER_CM);
        currentState = MOTEUR2_FINAL_STEP;
      } else if (stepper1.distanceToGo() != 0) {
        stepper1.run();
      } else {
        waitStart = millis();
        currentState = MOTEUR1_STEP_WAIT;
      }
      break;

    case MOTEUR2_FINAL_STEP:
      if (stepper2.distanceToGo() != 0) {
        stepper2.run();
      } else {
        Serial.println("Moteur2 avancé 1cm -> pause 4s puis moteur1 reprend pas-à-pas");
        waitStart = millis();
        currentState = PAUSE_BEFORE_REPEAT;
      }
      break;

    case PAUSE_BEFORE_REPEAT:
      if (millis() - waitStart >= 4000) {
        currentState = MOTEUR1_STEP_WAIT;
      }
      break;
  }

  lastBtn1 = s1;
  lastBtn2 = s2;
  lastBtn3 = s3;
  lastBtn4 = s4;
}

void reculerEtStopper(MeStepper &stepper, int &dir) {
  long pos = stepper.currentPosition();
  stepper.moveTo(pos);
  while (stepper.distanceToGo() != 0) stepper.run();
  dir = -dir;
  Serial.println("CHANGEMENT_DIRECTION");  // 👈 envoie un signal pour MATLAB
  stepper.moveTo(pos + dir * STEPS_PER_CM);
  while (stepper.distanceToGo() != 0) stepper.run();
  Serial.println("Recul terminé");
}

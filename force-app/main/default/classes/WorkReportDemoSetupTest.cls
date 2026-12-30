@IsTest
private class WorkReportDemoSetupTest {
  private static final String TEST_FED_ID = 'wr-test-restricted-user';

  private static User runner() {
    return new User(Id = UserInfo.getUserId());
  }

  private static List<User> restrictedUsers() {
    return [
      SELECT Id, Profile.Name
      FROM User
      WHERE FederationIdentifier = :TEST_FED_ID
    ];
  }

  private static Integer assignmentCount(Id userId, String permSetName) {
    return [
      SELECT COUNT()
      FROM PermissionSetAssignment
      WHERE AssigneeId = :userId AND PermissionSet.Name = :permSetName
    ];
  }

  private static void setUpAndLoad() {
    WorkReportDemoSetup.restrictedUserFederationId = TEST_FED_ID;
    System.runAs(runner()) {
      WorkReportDemoSetup.setUpUsers();
    }
    System.runAs(runner()) {
      WorkReportDemoSetup.loadDemoRecords();
    }
  }

  @IsTest
  static void setUpUsersCreatesRestrictedUserOnce() {
    WorkReportDemoSetup.restrictedUserFederationId = TEST_FED_ID;
    System.runAs(runner()) {
      WorkReportDemoSetup.setUpUsers();
      WorkReportDemoSetup.setUpUsers();
    }
    List<User> users = restrictedUsers();
    Assert.areEqual(
      1,
      users.size(),
      'Exactly one restricted user should exist after two runs'
    );
    Assert.areEqual(
      'Standard Platform User',
      users[0].Profile.Name,
      'Restricted user should use the Standard Platform User profile'
    );
    Assert.areEqual(
      1,
      assignmentCount(users[0].Id, 'Work_Report_User'),
      'Restricted user should have one Work_Report_User assignment'
    );
    Assert.areEqual(
      1,
      assignmentCount(UserInfo.getUserId(), 'Work_Report_Admin'),
      'Running user should have one Work_Report_Admin assignment'
    );
  }

  @IsTest
  static void setUpUsersKeepsExistingAdminAssignment() {
    WorkReportDemoSetup.restrictedUserFederationId = TEST_FED_ID;
    PermissionSet adminSet = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = 'Work_Report_Admin'
    ];
    System.runAs(runner()) {
      if (assignmentCount(UserInfo.getUserId(), 'Work_Report_Admin') == 0) {
        insert new PermissionSetAssignment(
          AssigneeId = UserInfo.getUserId(),
          PermissionSetId = adminSet.Id
        );
      }
    }
    System.runAs(runner()) {
      WorkReportDemoSetup.setUpUsers();
    }
    Assert.areEqual(
      1,
      assignmentCount(UserInfo.getUserId(), 'Work_Report_Admin'),
      'Existing admin assignment should not be duplicated'
    );
  }

  @IsTest
  static void setUpUsersAddsMissingAdminAssignment() {
    WorkReportDemoSetup.restrictedUserFederationId = TEST_FED_ID;
    System.runAs(runner()) {
      delete [
        SELECT Id
        FROM PermissionSetAssignment
        WHERE
          AssigneeId = :UserInfo.getUserId()
          AND PermissionSet.Name = 'Work_Report_Admin'
      ];
    }
    System.runAs(runner()) {
      WorkReportDemoSetup.setUpUsers();
    }
    Assert.areEqual(
      1,
      assignmentCount(UserInfo.getUserId(), 'Work_Report_Admin'),
      'Missing admin assignment should be created'
    );
  }

  @IsTest
  static void loadDemoRecordsCreatesSixRecordsWithOwners() {
    WorkReportDemoSetup.restrictedUserFederationId = TEST_FED_ID;
    System.runAs(runner()) {
      WorkReportDemoSetup.setUpUsers();
    }
    System.runAs(runner()) {
      insert new Work_Report__c(Name = 'Not demo');
    }
    Integer loaded;
    System.runAs(runner()) {
      loaded = WorkReportDemoSetup.loadDemoRecords();
    }
    Assert.areEqual(6, loaded, 'loadDemoRecords should report six records');
    assertSixRecordsWithOwners();
    System.runAs(runner()) {
      WorkReportDemoSetup.loadDemoRecords();
    }
    assertSixRecordsWithOwners();
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM Work_Report__c WHERE Name = 'Not demo'],
      'Non-demo record should be deleted'
    );
  }

  private static void assertSixRecordsWithOwners() {
    Id restrictedId = restrictedUsers()[0].Id;
    List<Work_Report__c> reports = [
      SELECT Name, OwnerId
      FROM Work_Report__c
      ORDER BY Name
    ];
    Assert.areEqual(6, reports.size(), 'Exactly six Work Reports should exist');
    for (Work_Report__c report : reports) {
      Id expected = new Set<String>{ 'WR-001', 'WR-002', 'WR-003' }
          .contains(report.Name)
        ? restrictedId
        : UserInfo.getUserId();
      Assert.areEqual(
        expected,
        report.OwnerId,
        'Unexpected owner for ' + report.Name
      );
    }
  }

  @IsTest
  static void handOverFailsWhenDemoRecordsMissing() {
    WorkReportDemoSetup.restrictedUserFederationId = TEST_FED_ID;
    System.runAs(runner()) {
      WorkReportDemoSetup.setUpUsers();
    }
    Boolean thrown = false;
    System.runAs(runner()) {
      insert new Work_Report__c(Name = 'WR-001');
      try {
        WorkReportDemoSetup.handOverWorkReports();
      } catch (WorkReportDemoSetup.DemoSetupException e) {
        thrown = true;
      }
    }
    Assert.isTrue(
      thrown,
      'Hand-over should fail unless all three demo records exist'
    );
  }

  @IsTest
  static void pickRandomReachesEveryActivePicklistValue() {
    Assert.areEqual(
      3,
      assertAllValuesReachable(Work_Report__c.Status__c),
      'Status should have three active values'
    );
    Assert.areEqual(
      3,
      assertAllValuesReachable(Work_Report__c.Customer_Feedback__c),
      'Customer Feedback should have three active values'
    );
  }

  private static Integer assertAllValuesReachable(Schema.SObjectField field) {
    Set<String> expected = new Set<String>();
    for (Schema.PicklistEntry entry : field.getDescribe().getPicklistValues()) {
      if (entry.isActive()) {
        expected.add(entry.getValue());
      }
    }
    Set<String> actual = new Set<String>();
    for (Integer i = 0; i < expected.size(); i++) {
      WorkReportDemoSetup.forcedRandomIndex = i;
      actual.add(WorkReportDemoSetup.pickRandom(field));
    }
    Assert.areEqual(
      expected,
      actual,
      'Every active value should be reachable for ' + field
    );
    return actual.size();
  }

  @IsTest
  static void pickRandomWithoutForcedIndexReturnsActiveValue() {
    WorkReportDemoSetup.forcedRandomIndex = null;
    Set<String> allowed = new Set<String>{ 'Draft', 'Revision', 'Approved' };
    Assert.isTrue(
      allowed.contains(
        WorkReportDemoSetup.pickRandom(Work_Report__c.Status__c)
      ),
      'Random pick should be an active value'
    );
  }

  @IsTest
  static void parseCsvReadsTheRealResource() {
    String body = [
        SELECT Body
        FROM StaticResource
        WHERE Name = 'WorkReportDemoData'
      ]
      .Body.toString();
    List<Map<String, String>> rows = WorkReportDemoSetup.parseCsv(body);
    Assert.areEqual(6, rows.size(), 'Demo data should have six rows');
    for (Integer i = 0; i < rows.size(); i++) {
      Assert.areEqual(
        'WR-00' + (i + 1),
        rows[i].get('Name'),
        'Rows should be in order'
      );
    }
  }

  @IsTest
  static void parseCsvRejectsWrongColumnCount() {
    Boolean thrown = false;
    try {
      WorkReportDemoSetup.parseCsv(
        'Name,Status__c\r\nWR-001,Draft\r\nWR-002\r\n'
      );
    } catch (WorkReportDemoSetup.DemoSetupException e) {
      thrown = true;
    }
    Assert.isTrue(
      thrown,
      'A row with the wrong column count should be rejected'
    );
  }

  @IsTest
  static void restrictedUserCannotRunSetup() {
    WorkReportDemoSetup.restrictedUserFederationId = TEST_FED_ID;
    System.runAs(runner()) {
      WorkReportDemoSetup.setUpUsers();
    }
    User restricted = restrictedUsers()[0];
    Boolean setUpThrown = false;
    Boolean loadThrown = false;
    System.runAs(restricted) {
      try {
        WorkReportDemoSetup.setUpUsers();
      } catch (Exception e) {
        setUpThrown = true;
      }
      try {
        WorkReportDemoSetup.loadDemoRecords();
      } catch (Exception e) {
        loadThrown = true;
      }
    }
    Assert.isTrue(setUpThrown, 'setUpUsers should reject the restricted user');
    Assert.isTrue(
      loadThrown,
      'loadDemoRecords should reject the restricted user'
    );
  }

  @IsTest
  static void restrictedUserSeesOnlyHandedOverRecords() {
    setUpAndLoad();
    User restricted = restrictedUsers()[0];
    System.runAs(restricted) {
      List<Work_Report__c> visible = [
        SELECT Id, Name
        FROM Work_Report__c
        WITH USER_MODE
      ];
      Assert.areEqual(
        3,
        visible.size(),
        'Restricted user should see exactly three records'
      );
      Schema.DescribeFieldResult feedback = Schema.SObjectType.Work_Report__c.fields.Customer_Feedback__c;
      Assert.isTrue(
        feedback.isAccessible(),
        'Customer Feedback should be readable'
      );
      Assert.isFalse(
        feedback.isUpdateable(),
        'Customer Feedback should be read-only'
      );
      Assert.isTrue(
        Schema.SObjectType.Work_Report__c.fields.Status__c.isUpdateable(),
        'Status should be editable'
      );
    }
  }

  @IsTest
  static void statusDefaultsToDraft() {
    String defaultValue;
    for (
      Schema.PicklistEntry entry : Work_Report__c.Status__c.getDescribe()
        .getPicklistValues()
    ) {
      if (entry.isDefaultValue()) {
        defaultValue = entry.getValue();
      }
    }
    Assert.areEqual(
      'Draft',
      defaultValue,
      'Draft should be the default Status'
    );
  }
}

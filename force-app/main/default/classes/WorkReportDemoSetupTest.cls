@IsTest
private class WorkReportDemoSetupTest {
  private static final String TEST_FED_ID = 'wr-test-restricted-user';

  private static User runner() {
    WorkReportDemoSetup.restrictedUserFederationId = TEST_FED_ID;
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
    System.runAs(runner()) {
      WorkReportDemoSetup.setUpUsers();
    }
    System.runAs(runner()) {
      WorkReportDemoSetup.loadDemoRecords();
    }
  }

  @IsTest
  static void setUpUsersCreatesRestrictedUserOnce() {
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
  static void setUpUsersStopsWhenRestrictedUserInactive() {
    System.runAs(runner()) {
      WorkReportDemoSetup.setUpUsers();
    }
    User restricted = restrictedUsers()[0];
    System.runAs(runner()) {
      update new User(Id = restricted.Id, IsActive = false);
    }
    String message;
    System.runAs(runner()) {
      try {
        WorkReportDemoSetup.setUpUsers();
      } catch (AuraHandledException e) {
        message = e.getMessage();
      }
    }
    Assert.areEqual(
      'The restricted demo user (' +
        [SELECT Username FROM User WHERE Id = :restricted.Id]
        .Username +
        ') is inactive. An admin deactivated it. Reactivate it in Setup > Users, then run setup again.',
      message,
      'setUpUsers should tell the admin to reactivate the user'
    );
    Assert.isFalse(
      [SELECT IsActive FROM User WHERE Id = :restricted.Id].IsActive,
      'setUpUsers should leave the restricted user inactive'
    );
  }

  @IsTest
  static void setUpUsersAddsMissingAdminAssignment() {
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
      SELECT
        Name,
        OwnerId,
        Report_Date__c,
        Status__c,
        Description__c,
        Notes__c,
        Customer_Feedback__c
      FROM Work_Report__c
      ORDER BY Name
    ];
    Assert.areEqual(6, reports.size(), 'Exactly six Work Reports should exist');
    assertCsvValues(reports);
    for (Work_Report__c report : reports) {
      Id expected = WorkReportDemoSetup.HAND_OVER_NAMES.contains(report.Name)
        ? restrictedId
        : UserInfo.getUserId();
      Assert.areEqual(
        expected,
        report.OwnerId,
        'Unexpected owner for ' + report.Name
      );
    }
  }

  private static String demoCsvBody() {
    return [
        SELECT Body
        FROM StaticResource
        WHERE Name = :WorkReportDemoSetup.RESOURCE_NAME
      ]
      .Body.toString();
  }

  private static List<Map<String, String>> demoCsvRows() {
    return WorkReportDemoSetup.parseCsv(demoCsvBody());
  }

  private static void assertCsvValues(List<Work_Report__c> reports) {
    List<Map<String, String>> rows = demoCsvRows();
    Assert.areEqual(rows.size(), reports.size(), 'One record per CSV row');
    for (Integer i = 0; i < rows.size(); i++) {
      Map<String, String> row = rows[i];
      Work_Report__c report = reports[i];
      for (String column : row.keySet()) {
        Object actual = report.get(column);
        Assert.areEqual(
          actual instanceof Date
            ? (Object) Date.valueOf(row.get(column))
            : row.get(column),
          actual,
          column + ' should match the CSV for ' + report.Name
        );
      }
    }
    Map<String, Work_Report__c> byName = new Map<String, Work_Report__c>();
    for (Work_Report__c report : reports) {
      byName.put(report.Name, report);
    }
    Assert.areEqual(
      'Revision',
      byName.get('WR-002').Status__c,
      'WR-002 Status__c should be Revision'
    );
    Assert.areEqual(
      'Negative',
      byName.get('WR-002').Customer_Feedback__c,
      'WR-002 Customer_Feedback__c should be Negative'
    );
    Assert.areEqual(
      Date.newInstance(2026, 11, 9),
      byName.get('WR-002').Report_Date__c,
      'WR-002 Report_Date__c should be 2026-11-09'
    );
    Assert.areEqual(
      'Approved',
      byName.get('WR-005').Status__c,
      'WR-005 Status__c should be Approved'
    );
    Assert.areEqual(
      'Positive',
      byName.get('WR-005').Customer_Feedback__c,
      'WR-005 Customer_Feedback__c should be Positive'
    );
  }

  @IsTest
  static void handOverFailsWhenDemoRecordsMissing() {
    System.runAs(runner()) {
      WorkReportDemoSetup.setUpUsers();
    }
    String message;
    System.runAs(runner()) {
      insert new Work_Report__c(Name = 'WR-001');
      try {
        WorkReportDemoSetup.handOverWorkReports();
      } catch (WorkReportDemoSetup.DemoSetupException e) {
        message = e.getMessage();
      }
    }
    Assert.areEqual(
      'Expected 3 demo Work Reports to hand over but found 1.',
      message,
      'Hand-over should fail with its own count message'
    );
  }

  @IsTest
  static void handOverFailsWhenRestrictedUserInactive() {
    setUpAndLoad();
    User restricted = restrictedUsers()[0];
    System.runAs(runner()) {
      update new User(Id = restricted.Id, IsActive = false);
    }
    String message;
    System.runAs(runner()) {
      try {
        WorkReportDemoSetup.handOverWorkReports();
      } catch (WorkReportDemoSetup.DemoSetupException e) {
        message = e.getMessage();
      }
    }
    Assert.areEqual(
      'Expected exactly one active restricted user but found 0.',
      message,
      'Hand-over should fail when the restricted user is inactive'
    );
  }

  @IsTest
  static void deleteAllWorkReportsRemovesEveryRecord() {
    setUpAndLoad();
    System.runAs(runner()) {
      WorkReportDemoSetup.deleteAllWorkReports();
    }
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM Work_Report__c],
      'deleteAllWorkReports should remove every Work Report'
    );
  }

  @IsTest
  static void parseCsvReadsTheRealResource() {
    List<Map<String, String>> rows = demoCsvRows();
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
  static void demoCsvHasNoQuotedFields() {
    System.runAs(runner()) {
      Assert.isFalse(
        demoCsvBody().contains('"'),
        'The demo CSV contains a double quote, but parseCsv does not support quoted fields'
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
    setUpAndLoad();
    User restricted = restrictedUsers()[0];
    String setUpMessage;
    String loadMessage;
    String deleteMessage;
    String handOverMessage;
    System.runAs(restricted) {
      try {
        WorkReportDemoSetup.setUpUsers();
      } catch (Exception e) {
        setUpMessage = e.getMessage();
      }
      try {
        WorkReportDemoSetup.loadDemoRecords();
      } catch (Exception e) {
        loadMessage = e.getMessage();
      }
      try {
        WorkReportDemoSetup.deleteAllWorkReports();
      } catch (Exception e) {
        deleteMessage = e.getMessage();
      }
      try {
        WorkReportDemoSetup.handOverWorkReports();
      } catch (Exception e) {
        handOverMessage = e.getMessage();
      }
    }
    Assert.isNotNull(
      setUpMessage,
      'setUpUsers should reject the restricted user'
    );
    Assert.isTrue(
      setUpMessage.contains('Manage Users'),
      'setUpUsers should fail on the Manage Users check but said: ' +
      setUpMessage
    );
    Assert.isNotNull(
      loadMessage,
      'loadDemoRecords should reject the restricted user'
    );
    Assert.isTrue(
      loadMessage.contains('Manage Users'),
      'loadDemoRecords should fail on the Manage Users check but said: ' +
      loadMessage
    );
    Assert.isNotNull(
      deleteMessage,
      'deleteAllWorkReports should reject the restricted user'
    );
    Assert.isTrue(
      deleteMessage.contains('Manage Users'),
      'deleteAllWorkReports should fail on the Manage Users check but said: ' +
      deleteMessage
    );
    Assert.isNotNull(
      handOverMessage,
      'handOverWorkReports should reject the restricted user'
    );
    Assert.isTrue(
      handOverMessage.contains('Manage Users'),
      'handOverWorkReports should fail on the Manage Users check but said: ' +
      handOverMessage
    );
    Assert.areEqual(
      6,
      [SELECT COUNT() FROM Work_Report__c],
      'The rejected call should leave the demo records untouched'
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
  static void permissionSetsGrantTheDocumentedAccess() {
    System.runAs(runner()) {
      FieldPermissions adminField = fieldPermissions('Work_Report_Admin');
      Assert.isTrue(
        adminField.PermissionsEdit,
        'Work_Report_Admin should edit Customer Feedback'
      );
      FieldPermissions userField = fieldPermissions('Work_Report_User');
      Assert.isTrue(
        userField.PermissionsRead,
        'Work_Report_User should read Customer Feedback'
      );
      Assert.isFalse(
        userField.PermissionsEdit,
        'Work_Report_User should not edit Customer Feedback'
      );
      ObjectPermissions adminObject = [
        SELECT PermissionsViewAllRecords, PermissionsModifyAllRecords
        FROM ObjectPermissions
        WHERE
          Parent.Name = 'Work_Report_Admin'
          AND SobjectType = 'Work_Report__c'
      ];
      Assert.isTrue(
        adminObject.PermissionsViewAllRecords,
        'Work_Report_Admin should have View All on Work Report'
      );
      Assert.isTrue(
        adminObject.PermissionsModifyAllRecords,
        'Work_Report_Admin should have Modify All on Work Report'
      );
    }
  }

  private static FieldPermissions fieldPermissions(String permSetName) {
    return [
      SELECT PermissionsRead, PermissionsEdit
      FROM FieldPermissions
      WHERE
        Parent.Name = :permSetName
        AND Field = 'Work_Report__c.Customer_Feedback__c'
    ];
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
